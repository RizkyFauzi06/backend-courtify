import 'dart:io';
import 'package:backend_lapangan_server/utils/datetime.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  final pool = context.read<MySQLConnectionPool>();

  // Ambil ID User karena harus udah login
  final idPengguna = context.read<int>();
  if (idPengguna == 0) {
    return Response.json(statusCode: 401, body: {'error': 'Unauthorized'});
  }

  if (context.request.method == HttpMethod.get) {
    try {
      await pool.execute('''
        UPDATE Pemesanan 
        SET Status = 'kedaluwarsa' 
        WHERE Status = 'menunggu_pembayaran' 
          AND Kedaluwarsa_pada < NOW()
        ''');
      final result = await pool.execute(
        '''
        SELECT 
          p.Id_pemesanan, p.Id_lapangan, p.Total_harga, p.Status, 
          p.Waktu_mulai, p.Waktu_selesai, p.Url_bukti_bayar,
          l.Nama_lapangan, l.Tipe_lapangan, l.Nomor_rekening
        FROM Pemesanan p
        JOIN Lapangan l ON p.Id_lapangan = l.Id_lapangan
        WHERE p.Id_pengguna = :uid
        ORDER BY p.Dibuat_pada DESC
        ''',
        {'uid': idPengguna},
      );

      // Ubah ke List Map
      final dataList = result.rows.map((r) => r.assoc()).toList();
      return Response.json(body: {'data': dataList});
    } catch (e) {
      print('Error Get History: $e');
      return Response.json(
        statusCode: 500,
        body: {'error': 'Gagal ambil history'},
      );
    }
  }

  if (context.request.method == HttpMethod.post) {
    try {
      final body = await context.request.json() as Map<String, dynamic>;
      final idLapangan = body['Id_lapangan'] as int?;
      if (idLapangan == null) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Id_lapangan wajib diisi.'},
        );
      }

      final waktuMulaiRaw = body['Waktu_mulai'];
      late final DateTime waktuMulai;
      try {
        waktuMulai = DateTime.parse(waktuMulaiRaw.toString());
      } catch (_) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Waktu_mulai tidak valid.'},
        );
      }

      final waktuSelesaiRaw = body['Waktu_selesai'];
      late final DateTime waktuSelesai;
      try {
        waktuSelesai = DateTime.parse(waktuSelesaiRaw.toString());
      } catch (_) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Waktu_selesai tidak valid.'},
        );
      }

      if (!waktuSelesai.isAfter(waktuMulai)) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Waktu_selesai harus setelah Waktu_mulai.'},
        );
      }

      // Ambil Harga Dasar Lapangan
      final fieldRes = await pool.execute(
        'SELECT Harga_per_jam, Nomor_rekening FROM Lapangan WHERE Id_lapangan = :id',
        {'id': idLapangan},
      );

      if (fieldRes.rows.isEmpty) {
        return Response.json(
          statusCode: 404,
          body: {'error': 'Lapangan tidak ditemukan'},
        );
      }
      final hargaPerJam = double.parse(
        fieldRes.rows.first.colByName('Harga_per_jam')!,
      );
      final noRekening = fieldRes.rows.first.colByName('Nomor_rekening') ?? '-';

      // Hitung Durasi
      final durationHours =
          waktuSelesai.difference(waktuMulai).inMinutes / 60.0;
      final hargaDasar = double.parse(
        (durationHours * hargaPerJam).toStringAsFixed(2),
      );

      //Diskon
      var persenDiskon = 0.0;
      final diskonResult = await pool.execute(
        '''
        SELECT T.Persen_diskon 
        FROM Langganan_Pengguna L
        JOIN Tingkatan_Membership T ON L.Id_tingkatan = T.Id_tingkatan
        WHERE L.Id_pengguna = :uid 
          AND L.Tanggal_kedaluwarsa > NOW()
      ''',
        {'uid': idPengguna},
      );

      if (diskonResult.rows.isNotEmpty) {
        final rawDiskon = diskonResult.rows.first.assoc()['Persen_diskon'];
        persenDiskon = double.tryParse(rawDiskon.toString()) ?? 0.0;
      }

      print('Diskon Akhir Dipakai: $persenDiskon %');

      final totalHarga = hargaDasar * (1 - (persenDiskon / 100));
      final jumlahDp = totalHarga * 0.5; // DP 50%
      final sisaBayar = totalHarga - jumlahDp;

      // Kita cari apakah ada jadwal yang
      final overlap = await pool.execute(
        '''
        SELECT * FROM Pemesanan ()
        WHERE Id_lapangan = :lid
          -- Cek Waktu (Time Intersection Logic)
          AND :mulai < Waktu_selesai
          AND :selesai > Waktu_mulai
          
          -- HANYA status Aktif yang dianggap bentrok
          AND (
            Status = 'lunas' 
            OR Status = 'menunggu_verifikasi'
            -- Kalau menunggu_pembayaran, cek apakah masih berlaku (belum expired)
            OR (Status = 'menunggu_pembayaran' AND Kedaluwarsa_pada > NOW())
          )
          -- Pastikan status Batal/Expired diabaikan eksplisit (Double Safety)
          AND Status != 'dibatalkan'
          AND Status != 'kedaluwarsa'
        ''',
        {
          'lid': idLapangan,
          'mulai': waktuMulai.toIso8601String(),
          'selesai': waktuSelesai.toIso8601String(),
        },
      );

      if (overlap.rows.isNotEmpty) {
        // Debug biar tau ID mana yang bikin bentrok
        print('Jadwal Bentrok dengan ID: ${overlap.rows.first.colAt(0)}');
        return Response.json(
          statusCode: 409,
          body: {'error': 'Jadwal tumpang tindih.'},
        );
      }

      // Insert
      final now = DateTime.now();
      final dibuatPada = toMySqlDateTime(now);
      final kedaluwarsaPada = toMySqlDateTime(
        now.add(const Duration(minutes: 10)),
      );

      final result = await pool.execute(
        '''
        INSERT INTO Pemesanan
        (Id_pengguna, Id_lapangan, Waktu_mulai, Waktu_selesai, Total_harga, Jumlah_dp, Sisa_pembayaran, Status, Kedaluwarsa_pada, Dibuat_pada)
        VALUES (:uid, :lid, :mulai, :selesai, :total, :dp, :sisa, 'menunggu_pembayaran', :exp, :dibuat)
        ''',
        {
          'uid': idPengguna,
          'lid': idLapangan,
          'mulai': waktuMulai.toIso8601String(),
          'selesai': waktuSelesai.toIso8601String(),
          'total': totalHarga,
          'dp': jumlahDp,
          'sisa': sisaBayar,
          'exp': kedaluwarsaPada,
          'dibuat': dibuatPada,
        },
      );

      return Response.json(
        statusCode: 201,
        body: {
          'message': 'Booking berhasil',
          'id_pemesanan_baru': result.lastInsertID
              .toInt(), // PENTING: Harus int
          'total_harga': totalHarga,
          'jumlah_dp_wajib': jumlahDp,
          'batas_waktu_pembayaran': kedaluwarsaPada,
          'nomor_rekening': noRekening,
        },
      );
    } catch (e) {
      print('Error Booking: $e');
      return Response.json(statusCode: 500, body: {'error': 'Server Error'});
    }
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}
