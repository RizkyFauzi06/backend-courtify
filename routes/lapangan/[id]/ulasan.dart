import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

// Endpoint ini akan menangani: GET /lapangan/id/ulasan

Future<Response> onRequest(RequestContext context, String id) async {
  // hanya untuk GET
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  // Validasi ID Lapangan dari URL
  final idLapangan = int.tryParse(id);
  if (idLapangan == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'error': 'ID lapangan tidak valid.'},
    );
  }

  // Ambil pool koneksi (disediakan 'Resepsionis')
  final pool = context.read<MySQLConnectionPool>();

  try {
    // Kueri JOIN
    //  Kita 'SELECT' dari 'ulasan' dan 'JOIN' ke 'Pengguna'
    //  untuk mengambil nama dan foto profil si pemberi ulasan.
    //  Kita urutkan berdasarkan tanggal terbaru (DESC).
    final result = await pool.execute(
      '''
      SELECT 
        u.`Id_ulasan`, 
        u.`Rating`, 
        u.`Komentar`, 
        u.`Dibuat_pada`,
        p.`Nama_lengkap`,
        p.`Url_foto` AS `Foto_pengguna`
      FROM `ulasan` u
      JOIN `Pengguna` p ON u.`Id_pengguna` = p.`Id_pengguna`
      WHERE u.`Id_lapangan` = :id_lapangan
      ORDER BY u.`Dibuat_pada` DESC
      ''',
      {'id_lapangan': idLapangan},
    );

    // Ubah hasil kueri menjadi List<Map>
    final ulasanList = result.rows.map((row) => row.assoc()).toList();

    // Kembalikan data sebagai JSON
    return Response.json(body: {'data': ulasanList});
  } catch (e) {
    print(e);
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Terjadi kesalahan server saat mengambil ulasan.'},
    );
  }
}
