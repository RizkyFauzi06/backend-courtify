import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    print('Middleware Ulasan berjalan untuk: ${context.request.uri.path}');

    final env = context.read<DotEnv>();
    final secretkeyString = env['JWT_SECRET_KEY'];
    if (secretkeyString == null) {
      return Response.json(
          statusCode: 500, body: {'Error': 'Konfigurasi Server Error'});
    }
    final secretkey = SecretKey(secretkeyString);

    try {
      final authHeader = context.request.headers['Authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return Response.json(
            statusCode: 401, body: {'error': 'Token tidak ada atau invalid.'});
      }
      final token = authHeader.substring(7);
      final jwt = JWT.verify(token, secretkey);
      final payload = jwt.payload as Map<String, dynamic>;
      final userIdRaw = payload['id'];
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
        context.provide<int>(() => userId),
      );
    } on JWTExpiredException {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token telah kedaluwarsa.'},
      );
    } on JWTInvalidException {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token tidak valid.'},
      );
    } on JWTException catch (e) {
      print('JWTException: ${e.message}');
      return Response.json(
        statusCode: 401,
        body: {'error': 'Token tidak valid atau kedaluwarsa.'},
      );
    } catch (e) {
      print(e);
      return Response.json(
          statusCode: 500, body: {'error': 'Terjadi kesalahan server.'});
    }
  };
}
