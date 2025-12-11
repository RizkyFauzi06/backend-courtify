import 'dart:io';
import 'package:mysql_client/mysql_client.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  final pool = context.read<MySQLConnectionPool>();

  if (context.request.method == HttpMethod.post) {
    final idPengguna = context.read<int>();

    try {
      final body = await context.request.json() as Map<String, dynamic>;
      final idLapangan = body['Id_lapangan'] as int?;
      final rating = body['Rating'] as int?;
      final komentar = body['Komentar'] as String?;

      if (idLapangan == null || rating == null) {
        return Response.json(
            statusCode: 400,
            body: {'Error': 'Id_lapangan dan rating wajib di isi'});
      }

      if (rating < 1 || rating > 5) {
        return Response.json(
            statusCode: 400, body: {'error': 'Rating harus antara 1 dan 5.'});
      }

      final tglulasan = DateTime.now();
      final result = await pool.execute(
        ''' INSERT INTO `ulasan` (
      `Id_lapangan`, `Id_pengguna`, `Rating`, `Komentar`, `Dibuat_pada`
      )VALUES (
      :id_lapangan ,:id_pengguna, :rating, :komentar, :tgl
      )''',
        {
          'id_lapangan': idLapangan,
          'id_pengguna': idPengguna,
          'rating': rating,
          'komentar': komentar,
          'tgl': tglulasan,
        },
      );

      return Response.json(
        statusCode: 201, // 201 Created
        body: {
          'message': 'Ulasan berhasil dibuat.',
          'id_ulasan_baru': result.lastInsertID.toString(),
        },
      );
    } catch (e) {
      print(e);
      if (e.toString().contains('FOREIGN KEY constraint fails')) {
        return Response.json(
          statusCode: 404,
          body: {'error': 'Lapangan dengan ID tersebut tidak ditemukan.'},
        );
      }
      return Response.json(
        statusCode: 500,
        body: {'error': 'Terjadi kesalahan server saat mengirim ulasan.'},
      );
    }
  }
  return Response(statusCode: HttpStatus.methodNotAllowed);
}
