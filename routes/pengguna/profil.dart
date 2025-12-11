import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context) async {
  // 1. Cek Login (Middleware harus sudah jalan)
  final userId = context.read<int>();
  if (userId == 0) return Response(statusCode: HttpStatus.unauthorized);

  // 2. Hanya Method GET
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final pool = context.read<MySQLConnectionPool>();

  try {
    // 3. Ambil Data User dari DB
    final result = await pool.execute(
      'SELECT Id_pengguna, Nama_lengkap, Email, Url_foto, Role FROM Pengguna WHERE Id_pengguna = :id',
      {'id': userId},
    );

    if (result.rows.isEmpty) {
      return Response.json(statusCode: 404, body: {'error': 'User tidak ditemukan'});
    }

    final data = result.rows.first.assoc();

    // 4. Kirim Balik ke Flutter
    return Response.json(body: {'user': data});

  } catch (e) {
    return Response.json(statusCode: 500, body: {'error': e.toString()});
  }
}