import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

/// Endpoint: POST /tasks/cleanup_bookings
/// Otomatis dilindungi oleh 'routes/tasks/_middleware.dart'
Future<Response> onRequest(RequestContext context) async {
  //  Hanya izinkan POST
  if (context.request.method != HttpMethod.post) {
    return Response(
      statusCode: HttpStatus.methodNotAllowed,
      body: 'Method Not Allowed',
    );
  }

  // ambil pool koneksi database
  final pool = context.read<MySQLConnectionPool>();

  try {
    // jalankan UPDATE di server MySQL
    final result = await pool.execute('''
      UPDATE Pemesanan
      SET Status = 'kedaluwarsa'
      WHERE Status = 'menunggu_pembayaran'
        AND Batas_waktu_pembayaran < NOW()
    ''');

    // Logging info (opsional tapi berguna di server)
    print('[Cron Job] Total pemesanan kedaluwarsa: ${result.affectedRows}');

    // Kirim response sukses
    return Response.json(
      statusCode: 200,
      body: {
        'message': 'Tugas pembersihan selesai.',
        'pemesanan_kedaluwarsa': result.affectedRows, // integer
      },
    );
  } catch (e, st) {
    // Logging error lengkap
    print('[Cron Job] Error cleanup_bookings: $e\n$st');
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat pembersihan.'},
    );
  }
}
