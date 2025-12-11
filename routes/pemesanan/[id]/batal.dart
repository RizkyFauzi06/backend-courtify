import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

// Endpoint: POST /pemesanan/[id]/batal
// Tujuan: Customer membatalkan pesanan sendiri (hanya jika belum bayar)

Future<Response> onRequest(RequestContext context, String id) async {
  //Hanya izinkan POST
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  // Ambil aset
  final pool = context.read<MySQLConnectionPool>();
  final idPengguna = context.read<int>(); // Dari Satpam Pemesanan

  // Validasi ID URL
  final idPemesanan = int.tryParse(id);
  if (idPemesanan == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'ID Pemesanan tidak valid.'},
    );
  }

  try {
    // Cek Status & Kepemilikan Dulu
    final resultCek = await pool.execute(
      '''
      SELECT `Status` FROM `Pemesanan`
      WHERE `Id_pemesanan` = :id_pemesanan
      AND `Id_pengguna` = :id_pengguna
      ''',
      {'id_pemesanan': idPemesanan, 'id_pengguna': idPengguna},
    );

    if (resultCek.rows.isEmpty) {
      return Response.json(
        statusCode: 404,
        body: {'error': 'Pemesanan tidak ditemukan atau bukan milik Anda.'},
      );
    }

    final status = resultCek.rows.first.assoc()['Status'];

    // Validasi Bisnis: Hanya boleh batal jika BELUM bayar
    if (status != 'menunggu_pembayaran') {
      return Response.json(
        statusCode: 400, // Bad Request
        body: {
          'error':
              'Pesanan tidak bisa dibatalkan karena statusnya sudah "$status".',
        },
      );
    }

    // Eksekusi Pembatalan
    await pool.execute(
      '''
      UPDATE `Pemesanan`
      SET `Status` = 'dibatalkan'
      WHERE `Id_pemesanan` = :id_pemesanan
      ''',
      {'id_pemesanan': idPemesanan},
    );

    // Sukses
    return Response.json(
      statusCode: 200,
      body: {'message': 'Pesanan berhasil dibatalkan.'},
    );
  } catch (e) {
    print('Error batal pesanan: $e');
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat membatalkan pesanan.'},
    );
  }
}
