import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context) async {
  //Menolak Pengajuan owner
  if (context.request.method != HttpMethod.post) {
    return Response(statusCode: HttpStatus.methodNotAllowed);
  }

  final pool = context.read<MySQLConnectionPool>();

  try {
    final body = await context.request.json() as Map<String, dynamic>;
    final idPengajuan = body['Id_pengajuan'];

    if (idPengajuan == null) {
      return Response.json(
        statusCode: 400,
        body: {'error': 'Id_pengajuan wajib diisi.'},
      );
    }

    // Querry Menolak Pengajuan owner
    final result = await pool.execute(
      '''
      UPDATE Pengajuan_Owner 
      SET Status = 'ditolak' 
      WHERE Id_pengajuan = :id AND Status = 'menunggu_persetujuan'
      ''',
      {'id': idPengajuan},
    );

    if (result.affectedRows.toInt() == 0) {
      return Response.json(
        statusCode: 404,
        body: {'error': 'Pengajuan tidak ditemukan atau sudah diproses.'},
      );
    }

    return Response.json(body: {'message': 'Pengajuan berhasil ditolak.'});
  } catch (e) {
    return Response.json(statusCode: 500, body: {'error': e.toString()});
  }
}
