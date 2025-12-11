import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';

Handler middleware(Handler handler) {
  return (context) async {
    print('Middleware "Satpam Cron Job" berjalan...');

    // 1. Ambil .env
    // Kita gunakan try-catch kecil di sini kalau provider belum siap
    // (meskipun seharusnya sudah siap dari root middleware)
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

    // 2. Ambil header
    final requestSecret = context.request.headers['x-cron-secret'];

    // 3. Bandingkan
    if (requestSecret != cronSecret) {
      return Response.json(
        statusCode: 401, // Unauthorized
        body: {'error': 'Anda tidak memiliki otorisasi untuk tugas ini.'},
      );
    }

    // 4. LOLOS!
    return handler(context);
  };
}
