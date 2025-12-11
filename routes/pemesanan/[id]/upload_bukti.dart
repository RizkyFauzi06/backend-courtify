import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:path/path.dart' as path;

//menguoload bukti pesanan
Future<Response> onRequest(RequestContext context, String id) async {
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final pool = context.read<MySQLConnectionPool>();
  final idPengguna = context.read<int>();

  final idPemesanan = int.tryParse(id);
  if (idPemesanan == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'ID Pemesanan tidak valid.'},
    );
  }

  try {
    return await pool.transactional((conn) async {
      final q1 = await conn.execute(
        '''
        SELECT Status 
        FROM Pemesanan
        WHERE Id_pemesanan = :id_pemesanan
        AND Id_pengguna = :Id_pengguna
        FOR UPDATE
        ''',
        {'id_pemesanan': idPemesanan, 'Id_pengguna': idPengguna},
      );

      if (q1.rows.isEmpty) {
        return Response.json(
          statusCode: 404,
          body: {'error': 'Pemesanan tidak ditemukan atau bukan milik Anda.'},
        );
      }

      final status = q1.rows.first.colByName('Status');
      if (status != 'menunggu_pembayaran') {
        return Response.json(
          statusCode: 409,
          body: {'error': 'Pemesanan ini sudah dibayar atau kedaluwarsa.'},
        );
      }

      // Ambil file
      final formData = await context.request.formData();
      final file = formData.files['bukti'];

      if (file == null) {
        return Response.json(
          statusCode: 400,
          body: {'error': 'File bukti pembayaran tidak ditemukan.'},
        );
      }

      // Buat nama file
      final ext = path.extension(file.name);
      final filename =
          'bukti-$idPemesanan-${DateTime.now().millisecondsSinceEpoch}$ext';

      // Folder simpan
      final saveDir = path.join('public', 'uploads', 'bukti_bayar');
      final savePath = path.join(saveDir, filename);
      final publicUrl = '/uploads/bukti_bayar/$filename';

      final dir = Directory(saveDir);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }

      // Simpan file
      final bytes = await file.readAsBytes();
      await File(savePath).writeAsBytes(bytes);

      // Update database
      await conn.execute(
        '''
        UPDATE Pemesanan
        SET Url_bukti_bayar = :url,
            Status = 'menunggu_verifikasi'
        WHERE Id_pemesanan = :id_pemesanan
        ''',
        {'url': publicUrl, 'id_pemesanan': idPemesanan},
      );

      // Transactional() otomatis commit
      return Response.json(
        body: {
          'message':
              'Bukti pembayaran berhasil di-upload. Menunggu verifikasi.',
        },
      );
    });
  } catch (e) {
    print(e);
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan server saat upload bukti.'},
    );
  }
}
