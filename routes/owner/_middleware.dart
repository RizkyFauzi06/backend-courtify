import 'package:dart_frog/dart_frog.dart';
import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    // 1. Cek Header Authorization
    final authHeader = context.request.headers['Authorization'];
    if (authHeader == null || !authHeader.startsWith('Bearer ')) {
      return Response.json(
        statusCode: 401, 
        body: {'error': 'Token tidak ditemukan. Harap login.'}
      );
    }

    // 2. Ambil Token
    final token = authHeader.split(' ').last;

    try {
      // 3. Verifikasi Token
      // Pastikan JWT_SECRET_KEY sama dengan yang di file Login
      final env = context.read<DotEnv>(); 
      final secret = env['JWT_SECRET_KEY'] ?? 'rahasia_default_kalau_lupa'; 
      
      final jwt = JWT.verify(token, SecretKey(secret));
      
      // 4. Ambil ID User dari dalam Token
      final payload = jwt.payload as Map<String, dynamic>;
      final userId = payload['id']; // Pastikan waktu login key-nya 'id'

      if (userId is! int) {
        return Response.json(statusCode: 401, body: {'error': 'Token invalid'});
      }

      // 5. SIAPKAN ID AGAR BISA DIBACA OLEH FILE SELANJUTNYA
      // Ini bagian paling penting yang menyembuhkan error "context.read<int>"
      return handler(context.provide<int>(() => userId));

    } catch (e) {
      return Response.json(
        statusCode: 401, 
        body: {'error': 'Sesi habis atau token salah.'}
      );
    }
  };
}