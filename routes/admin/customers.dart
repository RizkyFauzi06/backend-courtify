import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context) async {
  // Hanya izinkan GET
  if (context.request.method != HttpMethod.get) {
    return Response.json(
      statusCode: HttpStatus.methodNotAllowed,
      body: {'error': 'Method not allowed. Gunakan GET.'},
    );
  }

  final pool = context.read<MySQLConnectionPool>();

  // Query daftar pengajuan yang sedang menunggu persetujuan
  final result = await pool.execute('''
    SELECT 
      p.Id_pengajuan,
      p.Status,
      p.Tgl_pengajuan,
      p.Nama_bisnis,
      p.Alasan,
      p.Url_ktp,
      u.Id_pengguna,
      u.Nama_lengkap,
      u.Email
    FROM pengajuan_owner p
    JOIN pengguna u ON p.Id_pengguna = u.Id_pengguna
    WHERE p.Status = 'menunggu_persetujuan'
    ORDER BY p.Tgl_pengajuan ASC
  ''');

  // Konversi hasil query ke List<Map>
  final daftar = result.rows.map((row) {
    return {
      'Id_pengajuan': row.colByName('Id_pengajuan'),
      'Status': row.colByName('Status'),
      'Tgl_pengajuan': row.colByName('Tgl_pengajuan'),
      'Id_pengguna': row.colByName('Id_pengguna'),
      'Nama_lengkap': row.colByName('Nama_lengkap'),
      'Email': row.colByName('Email'),
      'Url_ktp': row.colByName('Url_ktp'),
      'Nama_bisnis': row.colByName('Nama_bisnis'),
      'Alasan': row.colByName('Alasan'),
    };
  }).toList();

  return Response.json(
    statusCode: 200,
    body: {'pengajuan': daftar},
  );
}
