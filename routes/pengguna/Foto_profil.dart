import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:path/path.dart' as path;

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(statusCode: HttpStatus.methodNotAllowed);
  }

  final pool = context.read<MySQLConnectionPool>();
  final userId = context.read<int>();
  if (userId == null) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'User tidak terautentikasi.'},
    );
  }

  try {
    final fromdata =
        await context.request.formData(); //melihat from data dari request
    final file = fromdata.files['foto'];

    if (file == null) {
      return Response.json(
        statusCode: 400,
        body: {'Error': 'Tidak ada file photo yang di upload'},
      );
    }

    final extension = path.extension(file.name);
    final filename =
        '$userId-${DateTime.now().millisecondsSinceEpoch}$extension';
    final savePath = 'public/uploads/profil/$filename';
    final publicUrl = '/uploads/profil/$filename';

    final fileBytes = await file.readAsBytes();
    await File(savePath).writeAsBytes(fileBytes);

    await pool.execute(
      '''
      UPDATE `Pengguna` SET `Url_foto` = :url WHERE `Id_pengguna` = :id
    ''',
      {'url': publicUrl, 'id': userId},
    );

    // 8. Kirim balasan sukses
    return Response.json(
      body: {
        'message': 'Foto profil berhasil di-upload.',
        'url_foto': publicUrl,
      },
    );
  } catch (e) {
    print(e);
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan saat upload file.'},
    );
  }
}
