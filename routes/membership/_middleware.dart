import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

// middle ware membership / satpam
Handler middleware(Handler handler) {
  return (context) async {
    if (context.request.method == HttpMethod.get) {
      // jika get kembalikan fungsi ini
      return handler(context);
    }

    print(
      'Middleware "Membership" berjalan untuk: ${context.request.uri.path}',
    );

    final env = context.read<DotEnv>();
    final secretKeyString = env['JWT_SECRET_KEY'];
    if (secretKeyString == null) {
      return Response.json(
        statusCode: 500,
        body: {
          'error': 'Konfigurasi server error: JWT_SECRET_KEY tidak ditemukan.',
        },
      );
    }
    final secretKey = SecretKey(secretKeyString);

    try {
      final authHeader = context.request.headers['Authorization'];
      if (authHeader == null || !authHeader.startsWith('Bearer ')) {
        return Response.json(
          statusCode: 401,
          body: {'error': 'Token tidak ada atau invalid.'},
        );
      }

      final token = authHeader.substring(7);
      final jwt = JWT.verify(token, secretKey);
      final payload = jwt.payload as Map<String, dynamic>;

      final userIdRaw = payload['id'];
      late final int userId;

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

      return handler(context.provide<int>(() => userId));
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
    } catch (e, st) {
      print('Error middleware Membership: $e\n$st');
      return Response.json(
        statusCode: 500,
        body: {'error': 'Terjadi kesalahan server.'},
      );
    }
  };
}
