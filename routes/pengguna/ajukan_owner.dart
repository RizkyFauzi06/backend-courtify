import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:path/path.dart' as path;

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final contentType = context.request.headers['content-type'] ?? '';
  if (!contentType.contains('multipart/form-data')) {
    return Response.json(
        statusCode: 400, body: {'error': 'Harus multipart/form-data'});
  }

  final pool = context.read<MySQLConnectionPool>();
  final userId = context.read<int>();

  try {
    // Cek apakah sudah pernah mengajukan (status menunggu)
    final cek = await pool.execute(
        "SELECT 1 FROM Pengajuan_Owner WHERE Id_pengguna = :uid AND Status = 'menunggu_persetujuan'",
        {'uid': userId});

    if (cek.rows.isNotEmpty) {
      return Response.json(
          statusCode: 400,
          body: {'error': 'Anda Sedang dalam proses pengajuan'});
    }

    final formData = await context.request.formData();
    final bisnis = formData.fields['Nama_bisnis'];
    final alasan = formData.fields['Alasan'];
    final fileKtp = formData.files['foto_ktp']; // Key file

    if (bisnis == null || alasan == null || fileKtp == null) {
      return Response.json(
          statusCode: 400, body: {'error': 'Data & Foto KTP wajib lengkap.'});
    }

    final uploadDir = Directory('public/uploads/ktp');
    if (!uploadDir.existsSync()) uploadDir.createSync(recursive: true);

    final filename =
        'ktp-${userId}-${DateTime.now().millisecondsSinceEpoch}${path.extension(fileKtp.name)}';
    await File('${uploadDir.path}/$filename')
        .writeAsBytes(await fileKtp.readAsBytes());

    final urlKtp = 'uploads/ktp/$filename';

    // Insert Data Baru dengan Kolom Tambahan
    await pool.execute('''
      INSERT INTO Pengajuan_Owner 
      (Id_pengguna, Status, Tgl_pengajuan, Nama_bisnis, Alasan, Url_ktp) 
      VALUES 
      (:uid, 'menunggu_persetujuan', NOW(), :bisnis, :alasan, :ktp)
      ''', {'uid': userId, 'bisnis': bisnis, 'alasan': alasan, 'ktp': urlKtp});

    return Response.json(body: {'message': 'Pengajuan berhasil dikirim.'});
  } catch (e) {
    print("Error Ajukan Owner: $e");
    return Response.json(
        statusCode: 500, body: {'error': 'Terjadi kesalahan server.'});
  }
}
