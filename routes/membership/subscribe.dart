import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context) async {
  // Hanya POST
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  // Ambil koneksi dan userId
  final pool = context.read<MySQLConnectionPool>();
  final idPengguna = context.read<int>();

  try {
    // Baca dan validasi body JSON
    final bodyRaw = await context.request.body();
    final body = bodyRaw.isNotEmpty ? bodyRaw : '{}';
    Map<String, dynamic> data = {};
    if (bodyRaw.isNotEmpty) {
      try {
        final jsonBody = await context.request.json();
        if (jsonBody is Map<String, dynamic>) {
          data = jsonBody;
        } else {
          return Response.json(
            statusCode: 400,
            body: {'error': 'Body harus berupa JSON object.'},
          );
        }
      } catch (e) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'Body tidak valid JSON.'},
        );
      }
    }
    final idTingkatan = data['Id_tingkatan'];
    if (idTingkatan == null || idTingkatan is! int) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Id_tingkatan wajib diisi dan harus berupa angka.'},
      );
    }

    // Hitung tanggal langganan 30 hari
    final tglMulai = DateTime.now();
    final tglSelesai = tglMulai.add(const Duration(days: 30));

    String formatDate(DateTime dt) =>
        dt.toIso8601String().split('T').join(' ').split('.').first;

    //Insert atau update
    await pool.execute(
      '''
      INSERT INTO `Langganan_Pengguna` (
        `Id_pengguna`, `Id_tingkatan`, `Tanggal_mulai`, `Tanggal_kedaluwarsa`
      ) VALUES (
        :id_pengguna, :id_tingkatan, :tgl_mulai, :tgl_selesai
      )
      ON DUPLICATE KEY UPDATE
        `Id_tingkatan` = VALUES(`Id_tingkatan`),
        `Tanggal_mulai` = VALUES(`Tanggal_mulai`),
        `Tanggal_kedaluwarsa` = VALUES(`Tanggal_kedaluwarsa`)
      ''',
      {
        'id_pengguna': idPengguna,
        'id_tingkatan': idTingkatan,
        'tgl_mulai': formatDate(tglMulai),
        'tgl_selesai': formatDate(tglSelesai),
      },
    );

    // Balasan sukses
    return Response.json(
      statusCode: 200,
      body: {
        'message': 'Langganan berhasil diaktifkan atau diperbarui.',
        'tanggal_kedaluwarsa_baru': tglSelesai.toIso8601String(),
      },
    );
  } catch (e, st) {
    print('Error saat subscribe: $e\n$st');

    // Deteksi foreign key
    if (e.toString().contains('FOREIGN KEY constraint fails')) {
      return Response.json(
        statusCode: 404,
        body: {
          'error': 'Tingkatan membership dengan ID tersebut tidak ditemukan.',
        },
      );
    }

    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat membeli langganan.'},
    );
  }
}
