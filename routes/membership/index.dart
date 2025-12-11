import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

// Endpoint ini akan menangani: GET /membership

Future<Response> onRequest(RequestContext context) async {
  final pool = context.read<MySQLConnectionPool>();

  // Endpoint ini hanya untuk GET
  if (context.request.method == HttpMethod.get) {
    // Ambil pool koneksi (disediakan 'Resepsionis')

    try {
      // Kueri ambil semua paket
      final result = await pool.execute('''
      SELECT `Id_tingkatan`, `Nama_tingkatan`, `Harga_bulanan`, `Persen_diskon`
      FROM `Tingkatan_Membership`
      ORDER BY `Harga_bulanan` ASC
      ''');

      // Ubah hasil kueri menjadi List<Map>
      final paketList = result.rows.map((row) => row.assoc()).toList();

      // Kembalikan data sebagai JSON
      return Response.json(body: {'data': paketList});
    } catch (e) {
      print(e);
      return Response.json(
        statusCode: HttpStatus.internalServerError,
        body: {
          'error': 'Terjadi kesalahan server saat mengambil paket membership.',
        },
      );
    }
  }

  // POST: BERLANGGANAN
  if (context.request.method == HttpMethod.post) {
    final idPengguna = context.read<int>();
    if (idPengguna == 0) return Response(statusCode: 401);

    try {
      final body = await context.request.json() as Map<String, dynamic>;
      final idTingkatan = body['Id_tingkatan'];

      if (idTingkatan == null)
        return Response.json(statusCode: 400, body: {'error': 'Pilih paket.'});

      // memnbuat Status 'pending', belum aktif.
      await pool.execute(
        '''
        INSERT INTO `Langganan_Pengguna` 
        (`Id_pengguna`, `Id_tingkatan`, `Status`, `Tanggal_mulai`, `Tanggal_kedaluwarsa`)
        VALUES (:uid, :tid, 'pending', NOW(), NOW()) 
        ON DUPLICATE KEY UPDATE
        `Id_tingkatan` = :tid,
        `Status` = 'pending' 
        ''',
        {'uid': idPengguna, 'tid': idTingkatan},
      );

      return Response.json(
        body: {'message': 'Paket dipilih. Silakan upload bukti bayar.'},
      );
    } catch (e) {
      return Response.json(statusCode: 500, body: {'error': e.toString()});
    }
  }
  return Response(statusCode: HttpStatus.methodNotAllowed);
}
