import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    print('Middleware "Satpam Cron Job" berjalan...');
    String? cronSecret;
    try {
      final env = context.read<DotEnv>();
      cronSecret = env['CRON_SECRET_KEY'];
    } catch (e) {
      // Fallback jika terjadi kesalahan baca env
      return Response.json(
          statusCode: 500,
          body: {'error': 'Gagal membaca konfigurasi server.'});
    }

    if (cronSecret == null) {
      print('FATAL ERROR: CRON_SECRET_KEY tidak ada di .env');
      return Response.json(
          statusCode: 500, body: {'error': 'Konfigurasi server error.'});
    }

    // Ambil header
    final requestSecret = context.request.headers['x-cron-secret'];

    // Bandingkan
    if (requestSecret != cronSecret) {
      return Response.json(
        statusCode: 401, // Unauthorized
        body: {'error': 'Anda tidak memiliki otorisasi untuk tugas ini.'},
      );
    }

    // LOLOS!
    return handler(context);
  };
}
