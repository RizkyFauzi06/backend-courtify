import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    final path =
        context.request.uri.path; //memeriksa path yang sedang digunakan

    if (path == '/pengguna/login' || path == '/pengguna/daftar') {
      return handler(context); // jika login atau daftar maka
      //ngak usah cek token langsung ke code file nya aja//
    }

    print(
        'Middleware Pengguna Berjalan untuk rute: $path'); // yang lain kita cek

    final env = context.read<DotEnv>(); // mengambil semua file dari env
    final secretKeyString =
        env['JWT_SECRET_KEY']; // mengambil JWT secret key dari env
    if (secretKeyString == null) {
      //pengecekan jika null maka ada error
      return Response.json(
        statusCode: 500,
        body: {'Error': 'Konfigurasi Server Error'},
      );
    }
    final secretKey =
        SecretKey(secretKeyString); //kali ngak error jadikan object secret key

    try {
      //cara error handling di dart jadi kalo ada error bakal di catch
      final authHeader = context.request.headers['Authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return Response.json(
          statusCode: 401,
          body: {'Error': 'Token tidak ada atau invalid'},
        );
      }

      final token = authHeader.substring(7); //mendeclare token

      final jwt = JWT.verify(token, secretKey); //mengecek token dan secret key
      final payload = jwt.payload as Map<String, dynamic>; // membaca payload
      final userIdRaw = payload['id']; //mengambil id dari payload
      late final int userId;

// Pastikan userId pasti int
      if (userIdRaw is int) {
        userId = userIdRaw;
      } else if (userIdRaw is String) {
        final parsed = int.tryParse(userIdRaw);
        if (parsed == null) {
          return Response.json(
            statusCode: 401,
            body: {'error': 'Token tidak memiliki ID pengguna yang valid.'},
          );
        }
        userId = parsed;
      } else {
        return Response.json(
          statusCode: 401,
          body: {'error': 'Token tidak memiliki ID pengguna yang valid.'},
        );
      }

      return handler(
          context.provide<int>(() => userId)); // meng provide user id ke <int>
    } on JWTExpiredException {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token telah kedaluwarsa.'},
      );
    } on JWTInvalidException {
      // Token rusak / signature salah
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token tidak valid.'},
      );
    } on JWTException catch (e) {
      // Error JWT umum lainnya
      print('JWTException: ${e.message}');
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token tidak valid atau kedaluwarsa.'},
      );
    } catch (e) {
      print(e);
      return Response.json(
        statusCode: 500,
        body: {'error': 'Terjadi kesalahan server.'},
      );
    }
  };
}
