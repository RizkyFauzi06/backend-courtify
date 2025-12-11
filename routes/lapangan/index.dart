import 'dart:io';
import 'package:mysql_client/mysql_client.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  final pool = context.read<MySQLConnectionPool>();

  // --- 1. GET: AMBIL DATA (DENGAN FITUR SEARCH) ---
  if (context.request.method == HttpMethod.get) {
    try {
      // Ambil parameter search dari URL (contoh: /lapangan?search=futsal)
      final params = context.request.uri.queryParameters;
      final searchQuery = params['search'] ?? '';

      // Base Query
      var sql = '''
        SELECT 
          l.*, 
          GROUP_CONCAT(f.Url_foto) AS semua_foto
        FROM Lapangan l
        LEFT JOIN Foto_Lapangan f ON f.Id_lapangan = l.Id_lapangan
      ''';

      // Logika Filter Search (Nama ATAU No Rek)
      if (searchQuery.isNotEmpty) {
        sql += '''
          WHERE (l.Nama_lapangan LIKE :query OR l.Nomor_rekening LIKE :query)
        ''';
      }

      sql += ' GROUP BY l.Id_lapangan ORDER BY l.Id_lapangan DESC';

      final result = await pool.execute(sql, {
        'query': '%$searchQuery%', // % artinya "mengandung kata ini"
      });

      final lapanganList = result.rows.map((row) {
        final data = row.assoc();
        return data.map((key, value) {
          if (value is BigInt) return MapEntry(key, value.toString());
          return MapEntry(key, value);
        });
      }).toList();

      return Response.json(body: {'data': lapanganList});
    } catch (e) {
      return Response.json(statusCode: 500, body: {'error': e.toString()});
    }
  }

  // --- 2. POST: TAMBAH LAPANGAN (DENGAN NO REK) ---
  if (context.request.method == HttpMethod.post) {
    final idPemilik = context.read<int>(); // Dari Middleware

    try {
      final body = await context.request.json() as Map<String, dynamic>;

      // Ambil Data (Termasuk No Rekening)
      final nama = body['Nama_lapangan'];
      final noRek = body['Nomor_rekening'];
      final tipe = body['Tipe_lapangan'];
      final alamat = body['Alamat'];
      final harga = body['Harga_per_jam'];
      final deskripsi = body['Deskripsi'];

      // ... (Ambil field lain seperti jam buka/tutup dll) ...
      // Biar ringkas saya pakai variabel di atas, pastikan mappingnya benar.

      if (nama == null || harga == null) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Data wajib diisi'},
        );
      }

      final result = await pool.execute(
        '''
        INSERT INTO Lapangan (
          Id_pemilik, Nama_lapangan, Nomor_rekening, Tipe_lapangan, Alamat, Harga_per_jam,
          Deskripsi, Jam_buka_operasional, Jam_tutup_operasional, Latitude, Longitude
        ) VALUES (
          :uid, :nama, :norek, :tipe, :alamat, :harga,
          :desc, '08:00', '23:00', 0, 0
        )
        ''',
        {
          'uid': idPemilik,
          'nama': nama,
          'norek': noRek ?? '', // Simpan No Rek
          'tipe': tipe,
          'alamat': alamat,
          'harga': harga,
          'desc': deskripsi,
        },
      );

      return Response.json(
        statusCode: 201,
        body: {
          'message': 'Berhasil',
          'id_lapangan_baru': result.lastInsertID.toString(),
        },
      );
    } catch (e) {
      return Response.json(statusCode: 500, body: {'error': e.toString()});
    }
  }

  return Response(statusCode: HttpStatus.methodNotAllowed);
}
