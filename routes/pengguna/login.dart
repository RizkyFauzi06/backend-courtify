import 'dart:async';
import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:bcrypt/bcrypt.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.post) {
    // hanya boleh post
    return Response.json(
      statusCode: HttpStatus.methodNotAllowed,
      body: {'error': 'Method not allowed'},
    );
  }

  try {
    final pool = context.read<MySQLConnectionPool>(); // memanggil dan membaca poolconnection
    final env = context.read<DotEnv>(); // membaca env

    final body = await context.request.json() as Map<String, dynamic>; // type data yang punya key dan value
    final email = body['Email'] as String?;
    final password = body['Password'] as String?;

    // Validasi Input
    if (email == null ||
        password == null ||
        email.isEmpty ||
        password.isEmpty) {
      return Response.json(
        statusCode: HttpStatus.badRequest,
        body: {'error': 'Email dan Password wajib diisi'},
      );
    }

    //Query Database
    final result = await pool.execute(
      'SELECT `Id_pengguna`, `Password_hash`, `Role` FROM `Pengguna` WHERE `Email` = :email',
      {'email': email},
    );

    // Cek User Ditemukan
    if (result.rows.isEmpty) { // jika kosong atau ngak ada usernya
      return Response.json(
        statusCode: HttpStatus.unauthorized,
        body: {'error': 'Email atau password salah'}, // print ini
      );
    }

    final user = result.rows.first.assoc(); // user adalah hasil dari baris pertama dalam bentuk map
    final storedHash = user['Password_hash'] as String; // ubah user password_hash di db sebagai string
    final idPengguna =
        user['Id_pengguna']; // ambil isi id pengguna 
    final rolePengguna = user['Role'] as String; // ambil isi role 

    // Verifikasi Password
    final bool isPasswordValid = BCrypt.checkpw(password, storedHash); /*check passwordnya sama ngak degan password
                                                                        Hash yang ada di database*/

    if (!isPasswordValid) { // jika ngak ada
      return Response.json(
        statusCode: HttpStatus.unauthorized,
        body: {'error': 'Email atau password salah'},// output ini
      );
    }

    // Generate JWT
    final secretKeyString = env['JWT_SECRET_KEY']; // generate Jason web token dari env 

    if (secretKeyString == null || secretKeyString.isEmpty) { // jika ngak ada JWT di env maka 
      print('FATAL: JWT_SECRET_KEY tidak ditemukan di .env');
      return Response.json(
        statusCode: HttpStatus.internalServerError,
        body: {'error': 'Konfigurasi server bermasalah (JWT Secret missing)'},// print ini
      );
    }

    final secretKey = SecretKey(secretKeyString);// tandai JWT kita dengan secret key

    // ID dikonversi ke int dengan aman
    final userIdInt = int.tryParse(idPengguna.toString()) ?? 0; // ubah data type user ke int dan cek jika nul return 0

    final jwt = JWT(
      {
        'id': userIdInt,
        'role': rolePengguna,
        'exp': DateTime.now().add(Duration(days: 7)).millisecondsSinceEpoch ~/
            1000,
      },
    ); // membuat payload(data yang ingin disimpan) jadi
    // ini menyuruh membungkus nilai id dll dengan jwt

    final token = jwt.sign(secretKey); // kita sing / tandai dah itu jwt dengan secret key yang kita beri nama token

    // Response Sukses
    return Response.json(
      statusCode: HttpStatus.ok,
      body: {
        'message': 'Login berhasil',
        'token': token,
        'user': {'id': userIdInt, 'role': rolePengguna, 'email': email}
      },
    );
  } catch (e, stacktrace) {
    print('Error di Login: $e');
    print(stacktrace);

    // Pastikan selalu return JSON valid walau error server
    return Response.json(
      statusCode: HttpStatus.internalServerError,
      body: {'error': 'Terjadi kesalahan internal server: ${e.toString()}'},
    );
  }
}
