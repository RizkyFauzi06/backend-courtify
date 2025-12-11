import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  // Hanya izinkan metode GET
  if (context.request.method != HttpMethod.get) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  // Ambil koneksi database dari context
  final pool = context.read<MySQLConnectionPool>();

  // Ambil ID pengguna dari middleware (hasil verifikasi JWT)
  final idPengguna = context.read<int>();

  try {
    // Ambil data pemesanan milik pengguna (JOIN dengan tabel lapangan)
    final hasil = await pool.execute('''
      SELECT 
        p.Id_pemesanan,
        p.Id_lapangan,
        l.Nama_lapangan,
        p.Waktu_mulai,
        p.Waktu_selesai,
        p.Total_harga,
        p.Status,
        p.Kedaluwarsa_pada
      FROM pemesanan p
      JOIN lapangan l ON p.Id_lapangan = l.Id_lapangan
      WHERE p.Id_pengguna = :id_pengguna
      ORDER BY p.Waktu_mulai DESC
    ''', {
      'id_pengguna': idPengguna,
    });

    // Kalau belum ada riwayat pemesanan
    if (hasil.rows.isEmpty) {
      return Response.json(
        statusCode: 200,
        body: {'message': 'Belum ada riwayat pemesanan.'},
      );
    }

    // Ubah hasil query menjadi daftar JSON
    final daftarPemesanan = hasil.rows.map((row) {
      return {
        'id_pemesanan': row.colByName('Id_pemesanan'),
        'id_lapangan': row.colByName('Id_lapangan'),
        'nama_lapangan': row.colByName('Nama_lapangan'),
        'waktu_mulai': row.colByName('Waktu_mulai'),
        'waktu_selesai': row.colByName('Waktu_selesai'),
        'total_harga': row.colByName('Total_harga'),
        'status': row.colByName('Status'),
        'kedaluwarsa_pada': row.colByName('Kedaluwarsa_pada'),
      };
    }).toList();

    // Kirim hasil ke client
    return Response.json(
      statusCode: 200,
      body: {
        'pemesanan_saya': daftarPemesanan,
      },
    );
  } catch (e) {
    print('Error GET /pemesanan/saya: $e');
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server.'},
    );
  }
}
