import 'dart:async';
import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:bcrypt/bcrypt.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: HttpStatus.methodNotAllowed,
      body: {'error': 'Method not allowed'},
    );
  }

  try {
    final pool = context.read<MySQLConnectionPool>();
    final body = await context.request.json() as Map<String, dynamic>;

    final namaLengkap = body['Nama_lengkap'] as String?;
    final email = body['Email'] as String?;
    final password = body['Password'] as String?;

    // Default role 'Customer' untuk keamanan
    const role = 'Customer';

    if (namaLengkap == null || email == null || password == null) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'Nama_lengkap, Email, dan Password wajib diisi'},
      );
    }

    // Cek Email Duplikat
    final checkEmail = await pool.execute(
      'SELECT 1 FROM `Pengguna` WHERE `Email` = :email',
      {'email': email},
    );

    if (checkEmail.rows.isNotEmpty) {
      return Response.json(
        statusCode: HttpStatus.conflict, // 409 Conflict
        body: {'error': 'Email sudah terdaftar'},
      );
    }

    // Hash Password
    final passwordHash = BCrypt.hashpw(password, BCrypt.gensalt()); // ngubah nilainya jadi nilai unik
    final akunDibuatPada = DateTime.now();

    // Insert Data
    await pool.execute(
      '''
      INSERT INTO `Pengguna` 
        (`Nama_lengkap`, `Email`, `Password_hash`, `Role`, `Akun_dibuat_pada`)
      VALUES (:nama, :email, :hash, :role, :dibuat)
      ''',
      {
        'nama': namaLengkap,
        'email': email,
        'hash': passwordHash,
        'role': role,
        'dibuat': akunDibuatPada,
      },
    );

    return Response.json(
      statusCode: HttpStatus.created,
      body: {'message': 'Registrasi berhasil, silakan login'},
    );
  } catch (e) {
    print('Error di Register: $e');
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Gagal mendaftar: ${e.toString()}'},
    );
  }
}
