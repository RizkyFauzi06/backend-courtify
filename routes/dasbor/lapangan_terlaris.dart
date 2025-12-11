import 'package:mysql_client/mysql_client.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  // Hanya izinkan metode GET
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Hanya metode GET yang diizinkan.'},
    );
  }

  // Ambil koneksi database (pool) dan id pemilik dari Satpam public
  final pool = context.read<MySQLConnectionPool>();
  final idPemilik = context.read<int>();

  try {
    // Jalankan query untuk analitik lapangan terlaris
    final result = await pool.execute(
      '''
      SELECT 
        l.Nama_lapangan,
        COUNT(p.Id_pemesanan) AS jumlah_booking,
        COALESCE(SUM(p.Total_harga), 0) AS total_pendapatan_lapangan
      FROM Pemesanan p
      JOIN Lapangan l ON p.Id_lapangan = l.Id_lapangan
      WHERE l.Id_pemilik = :id_pemilik
      AND p.Status IN ('lunas', 'selesai')
      GROUP BY l.Id_lapangan, l.Nama_lapangan
      ORDER BY total_pendapatan_lapangan DESC;
    ''',
      {'id_pemilik': idPemilik},
    );

    // Parsing hasil query ke bentuk list JSON-friendly
    final data = result.rows.map((row) {
      return {
        'nama_lapangan': row.colByName('Nama_lapangan') ?? '',
        'jumlah_booking':
            int.tryParse(row.colByName('jumlah_booking') ?? '0') ?? 0,
        'total_pendapatan_lapangan':
            double.tryParse(
              row.colByName('total_pendapatan_lapangan') ?? '0',
            ) ??
            0.0,
      };
    }).toList();

    // Kirim response sukses
    return Response.json(statusCode: 200, body: {'data': data});
  } catch (e) {
    print('Error saat memuat data lapangan terlaris: $e');
    return Response.json(
      statusCode: 500,
      body: {
        'error': 'Terjadi kesalahan server saat memuat data lapangan terlaris.',
      },
    );
  }
}
