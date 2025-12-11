import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:path/path.dart' as path;

//logika upload gambar bukti memebership
Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post)
    return Response(statusCode: 405);

  final pool = context.read<MySQLConnectionPool>();
  final userId = context.read<int>();

  try {
    final formData = await context.request.formData();
    final file = formData.files['bukti']; // key file

    if (file == null)
      return Response.json(statusCode: 400, body: {'error': 'File wajib ada'});

    final filename =
        'member-$userId-${DateTime.now().millisecondsSinceEpoch}${path.extension(file.name)}';
    final savePath = 'public/uploads/membership/$filename';
    final publicUrl = '/uploads/membership/$filename';

    // Buat folder jika belum ada
    final dir = Directory('public/uploads/membership');
    if (!dir.existsSync()) dir.createSync(recursive: true);

    await File(savePath).writeAsBytes(await file.readAsBytes());

    // Update Database kita Simpan URL & Ubah Status jadi 'menunggu_verifikasi'
    await pool.execute(
      "UPDATE Langganan_Pengguna SET Url_bukti_bayar = :url, Status = 'menunggu_verifikasi' WHERE Id_pengguna = :uid",
      {'url': publicUrl, 'uid': userId},
    );

    return Response.json(body: {'message': 'Bukti terkirim. Menunggu Admin.'});
  } catch (e) {
    return Response.json(statusCode: 500, body: {'error': e.toString()});
  }
}
