import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';
import 'package:path/path.dart' as path;
import 'dart:core';

// upload foto la

Future<Response> onRequest(RequestContext context, String id) async {
  final pool = context.read<MySQLConnectionPool>();
  int? idPemilik;
  try {
    idPemilik = context.read<int>();
  } catch (_) {
    return Response.json(
      statusCode: 401,
      body: {'error': 'Tidak ada data login / ID pemilik tidak ditemukan.'},
    );
  }

  final idLapangan = int.tryParse(id);
  if (idLapangan == null) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'ID Lapangan tidak valid.'},
    );
  }
  try {
    final resultCek = await pool.execute(
      'SELECT `Id_pemilik` FROM `Lapangan` WHERE `Id_lapangan` = :id',
      {'id': idLapangan},
    );

    if (resultCek.rows.isEmpty) {
      return Response.json(
        statusCode: 404,
        body: {'error': 'Lapangan tidak ditemukan.'},
      );
    }

    final pemilikAsliValue = resultCek.rows.first.assoc()['Id_pemilik'];
    int? idPemilikAsli;

    if (pemilikAsliValue is BigInt) {
      final BigInt bigIntValue = pemilikAsliValue as BigInt;
      if (bigIntValue.bitLength <= 63) {
        idPemilikAsli = bigIntValue.toInt();
      } else {
        throw Exception('ID terlalu besar untuk dikonversi ke int.');
      }
    } else if (pemilikAsliValue is int) {
      idPemilikAsli = pemilikAsliValue as int?;
    } else if (pemilikAsliValue is String) {
      idPemilikAsli = int.tryParse(pemilikAsliValue);
    }
    if (idPemilikAsli != idPemilik) {
      return Response.json(
        statusCode: 403,
        body: {'error': 'Anda bukan pemilik sah dari lapangan ini.'},
      );
    }
  } catch (e) {
    print(e);
    return Response.json(
      statusCode: 500,
      body: {'error': 'Gagal memverifikasi kepemilikan.'},
    );
  }

  // Upload foto
  try {
    final formData = await context.request.formData();
    final file = formData.files['foto'];

    if (file == null) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Tidak ada file foto yang di-upload.'},
      );
    }

    final extension = path.extension(file.name);
    final filename =
        '${idLapangan}-${DateTime.now().millisecondsSinceEpoch}$extension';
    final saveDir = path.join('public', 'uploads', 'lapangan');
    final savePath = path.join(saveDir, filename);
    final publicUrl = '/uploads/lapangan/$filename';

    // Pastikan folder ada
    final dir = Directory(saveDir);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final fileBytes = await file.readAsBytes();
    await File(savePath).writeAsBytes(fileBytes);

    // Insert DB
    final stmt = await pool.prepare(
      'INSERT INTO `Foto_Lapangan` (`Id_lapangan`, `Url_foto`) VALUES (?, ?)',
    );
    await stmt.execute([idLapangan, publicUrl]);

    return Response.json(
      statusCode: 201,
      body: {
        'message': 'Foto lapangan berhasil di-upload.',
        'url_foto': publicUrl,
      },
    );
  } catch (e) {
    stderr.writeln(e);
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan saat upload file.'},
    );
  }
}
