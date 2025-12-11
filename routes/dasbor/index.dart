import 'package:mysql_client/mysql_client.dart';
import 'package:dart_frog/dart_frog.dart';

Future<Response> onRequest(RequestContext context) async {
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Hanya metode GET yang diizinkan.'},
    );
  }

  final pool = context.read<MySQLConnectionPool>(); // membaca isi _pool
  final idPemilik = context.read<int>(); // membaca id pemilik

  try {
    final result = await pool.execute(
      '''
      SELECT 
        COALESCE(SUM(p.Total_harga), 0) AS total_pendapatan,
        COUNT(p.Id_pemesanan) AS total_pemesanan_sukses,
        COALESCE(SUM(TIMESTAMPDIFF(MINUTE, p.Waktu_mulai, p.Waktu_selesai)) / 60, 0) AS total_jam_terpesan
      FROM Pemesanan p
      JOIN Lapangan l ON p.Id_lapangan = l.Id_lapangan
      WHERE l.Id_pemilik = :id_pemilik
      AND p.Status IN ('lunas', 'selesai');
    ''',
      {'id_pemilik': idPemilik},
    );

    final row = result.rows.first;
    final totalPendapatan = row.colByName(
      'total_pendapatan',
    ); //memanggil total data total pendapatan di DB sesuai id pemilik
    final totalPemesanan = row.colByName('total_pemesanan_sukses');
    final totalJam = row.colByName('total_jam_terpesan');

    return Response.json(
      statusCode: 200,
      body: {
        'total_pendapatan':
            double.tryParse(totalPendapatan ?? '0') ??
            0.0, //mengubah string ke int atau dpuble
        'total_pemesanan_sukses': int.tryParse(totalPemesanan ?? '0') ?? 0,
        'total_jam_terpesan': double.tryParse(totalJam ?? '0') ?? 0.0,
      },
    );
  } catch (e) {
    print('Error saat mengambil data dasbor: $e');
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat memuat data dasbor.'},
    );
  }
}
