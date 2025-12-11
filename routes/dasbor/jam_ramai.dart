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

  // Ambil koneksi pool dan id pemilik dari "Satpam Dasbor"
  final pool = context.read<MySQLConnectionPool>();
  final idPemilik = context.read<int>();

  try {
    // Jalankan query utama
    final result = await pool.execute('''
      SELECT 
        HOUR(p.Waktu_mulai) AS jam, 
        COUNT(p.Id_pemesanan) AS jumlah_booking
      FROM Pemesanan p
      JOIN Lapangan l ON p.Id_lapangan = l.Id_lapangan
      WHERE l.Id_pemilik = :id_pemilik
      AND p.Status IN ('lunas', 'selesai')
      GROUP BY jam
      ORDER BY jam ASC;
    ''', {'id_pemilik': idPemilik});

    // Parsing hasil query ke bentuk List<Map<String, dynamic>>
    final data = result.rows.map((row) {
      return {
        'jam': int.tryParse(row.colByName('jam') ?? '0') ?? 0,
        'jumlah_booking':
            int.tryParse(row.colByName('jumlah_booking') ?? '0') ?? 0,
      };
    }).toList();

    // Balasan sukses
    return Response.json(
      statusCode: 200,
      body: {'data': data},
    );
  } catch (e) {
    print('Error saat memuat data jam ramai: $e');
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat memuat data jam ramai.'},
    );
  }
}
