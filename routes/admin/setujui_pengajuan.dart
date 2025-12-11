import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context) async {
  // Hanya izinkan POST
  if (context.request.method != HttpMethod.post) {
    return Response.json(
      statusCode: 405,
      body: {'error': 'Method Not Allowed'},
    );
  }

  final pool = context.read<MySQLConnectionPool>();

  // Baca body JSON
  final body = await context.request.json();
  final idPengajuan = body['Id_pengajuan'];

  // Validasi ID
  if (idPengajuan == null || idPengajuan is! int) {
    return Response.json(
      statusCode: 400,
      body: {'error': 'Id_pengajuan wajib integer'},
    );
  }

  try {
    final result = await pool.transactional((conn) async {
      // Ambil data pengajuan untuk diverifikasi
      final q1 = await conn.execute(
        '''
        SELECT Id_pengguna, Status
        FROM Pengajuan_Owner
        WHERE Id_pengajuan = :id_pengajuan
        FOR UPDATE
        ''',
        {'id_pengajuan': idPengajuan},
      );

      if (q1.rows.isEmpty) {
        throw Exception('Pengajuan tidak ditemukan');
      }

      final row = q1.rows.first;
      final idPengguna = int.parse(row.colByName('Id_pengguna')!);
      final status = row.colByName('Status');

      if (status != 'menunggu_persetujuan') {
        throw Exception('Pengajuan tidak dalam status menunggu_persetujuan');
      }
      //Update role pengguna
      await conn.execute(
        '''
        UPDATE Pengguna
        SET Role = 'Owner'
        WHERE Id_pengguna = :id_pengguna
        ''',
        {'id_pengguna': idPengguna},
      );

      // Update status pengajuan
      await conn.execute(
        '''
        UPDATE Pengajuan_Owner
        SET Status = 'disetujui'
        WHERE Id_pengajuan = :id_pengajuan
        ''',
        {'id_pengajuan': idPengajuan},
      );
      return true;
    });

    if (result == true) {
      return Response.json(
        statusCode: 200,
        body: {'message': 'Pengguna berhasil dipromosikan menjadi Owner.'},
      );
    }

    // Fallback
    return Response.json(
      statusCode: 500,
      body: {'error': 'Terjadi kesalahan tidak dikenal'},
    );
  } catch (e) {
    return Response.json(statusCode: 400, body: {'error': e.toString()});
  }
}
