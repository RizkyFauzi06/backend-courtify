import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

// Endpoint: POST /admin/verifikasi_pembayaran
// Fungsi: Owner menerima ATAU menolak bukti bayar.

Future<Response> onRequest(RequestContext context) async {
  final pool = context.read<MySQLConnectionPool>();
  final idOwner = context.read<int>();

  if (idOwner == 0) {
    return Response.json(statusCode: 401, body: {'error': 'Unauthorized'});
  }

  // GET
  if (context.request.method == HttpMethod.get) {
    try {
      print('--- [DEBUG] MULAI REQUEST GET VERIFIKASI ---');
      print('Owner ID: $idOwner');

      // Query kita sederhanakan dulu & pastikan SELECT kolomnya aman
      final result = await pool.execute(
        '''
        SELECT 
          p.Id_pemesanan, 
          p.Total_harga, 
          p.Url_bukti_bayar,
          u.Nama_lengkap,
          l.Nama_lapangan
        FROM Pemesanan p
        JOIN Lapangan l ON p.Id_lapangan = l.Id_lapangan
        JOIN Pengguna u ON p.Id_pengguna = u.Id_pengguna
        WHERE l.Id_pemilik = :owner
          AND p.Status = 'menunggu_verifikasi'
        ORDER BY p.Dibuat_pada ASC
        ''',
        {'owner': idOwner},
      );

      print('--- [DEBUG] QUERY SUKSES. ROW: ${result.rows.length} ---');

      final listData = result.rows.map((row) {
        return {
          'Id_pemesanan': int.parse(row.colByName('Id_pemesanan')!),
          'Total_harga': row.colByName('Total_harga').toString(),

          'Url_bukti_bayar': row.colByName('Url_bukti_bayar'),
          'Nama_customer': row.colByName('Nama_lengkap'),
          'Nama_lapangan': row.colByName('Nama_lapangan'),
        };
      }).toList();

      return Response.json(body: {'data': listData});
    } catch (e, stack) {
      // PRINT ERROR DI TERMINAL BIAR KITA LIHAT
      print('CRASH SERVER: $e');
      print(stack);

      // KIRIM ERROR KE HP (Biar kamu bisa baca di layar)
      return Response.json(
        statusCode: 500,
        body: {'error': 'SQL Error: $e'}, // Kita kirim teks error aslinya
      );
    }
  }
  // 1. Endpoint ini hanya untuk POST
  if (context.request.method == HttpMethod.post) {
    try {
      // 3. Baca body JSON
      final body = await context.request.json() as Map<String, dynamic>;
      final idPemesanan = body['Id_pemesanan'] as int?;

      // [BARU] Baca status yang diinginkan admin ('lunas' atau 'dibatalkan')
      final statusKeputusan = body['Status'] as String?;

      // 4. Validasi Input
      if (idPemesanan == null || statusKeputusan == null) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Id_pemesanan dan Status wajib diisi.'},
        );
      }

      // Pastikan keputusan hanya boleh 'lunas' (Terima) atau 'dibatalkan' (Tolak)
      if (statusKeputusan != 'lunas' && statusKeputusan != 'dibatalkan') {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Status hanya boleh "lunas" atau "dibatalkan".'},
        );
      }

      // 5. Eksekusi sesuai keputusan
      IResultSet result;

      if (statusKeputusan == 'lunas') {
        // --- TERIMA (SETUJU) ---
        // Ubah jadi 'lunas' dan anggap uang masuk semua (Sisa = 0)
        result = await pool.execute(
          '''
        UPDATE `Pemesanan`
        SET `Status` = 'lunas',
            `Jumlah_dp` = `Total_harga`,
            `Sisa_pembayaran` = 0
        WHERE `Id_pemesanan` = :id
        AND `Status` = 'menunggu_verifikasi' 
        ''',
          {'id': idPemesanan},
        );
      } else {
        // ---  TOLAK (BATALKAN) ---
        // Ubah jadi 'dibatalkan'. Jadwal akan terbuka kembali untuk orang lain.
        result = await pool.execute(
          '''
        UPDATE `Pemesanan`
        SET `Status` = 'dibatalkan'
        WHERE `Id_pemesanan` = :id
        AND `Status` = 'menunggu_verifikasi' 
        ''',
          {'id': idPemesanan},
        );
      }

      //Cek apakah ada yang berubah
      if (result.affectedRows == 0) {
        return Response.json(
          statusCode: 404,
          body: {
            'error':
                'Pemesanan tidak ditemukan atau statusnya bukan "menunggu_verifikasi".',
          },
        );
      }

      // Kirim balasan sukses
      return Response.json(
        body: {
          'message': statusKeputusan == 'lunas'
              ? 'Pembayaran diterima. Status Lunas.'
              : 'Pembayaran ditolak. Pesanan dibatalkan.',
        },
      );
    } catch (e) {
      print(e);
      return Response.json(
        statusCode: 500,
        body: {
          'error': 'Terjadi kesalahan server saat memverifikasi pembayaran.',
        },
      );
    }
  }
  return Response(statusCode: HttpStatus.methodNotAllowed);
}
