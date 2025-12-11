import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    final env = context.read<DotEnv>();
    final secretKeyString = env['JWT_SECRET_KEY'];

    if (secretKeyString == null) {
      return Response.json(
        statusCode: 500,
        body: {
          'error': 'Konfigurasi server error: JWT_SECRET_KEY tidak ditemukan.'
        },
      );
    }
    ;
    final secretKey = SecretKey(secretKeyString);

    try {
      final authHeader = context.request.headers['Authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return Response.json(
            statusCode: 401, body: {'error': 'Token tidak ada atau invalid.'});
      }
      final token = authHeader.substring(7);
      final jwt = JWT.verify(token, secretKey);
      final payload = jwt.payload as Map<String, dynamic>;

      final role = payload['role'];
      if (role != 'Admin') {
        return Response.json(
          statusCode: 403,
          body: {'error': '403 Forbidden: Anda bukan Admin.'},
        );
      }

      final adminIdRaw = payload['id'];
      late final int adminId;
      if (adminIdRaw is int) {
        adminId = adminIdRaw;
      } else if (adminIdRaw is String) {
        final parsed = int.tryParse(adminIdRaw);
        if (parsed == null) {
          return Response.json(
            statusCode: 401,
            body: {'error': 'Token tidak memiliki ID pengguna yang valid.'},
          );
        }
        adminId = parsed;
      } else {
        return Response.json(
          statusCode: 401,
          body: {'error': 'Token tidak memiliki ID pengguna yang valid.'},
        );
      }
      return handler(context.provide<int>(() => adminId));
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
