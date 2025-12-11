import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

// Code untuk verifikasi membership

Future<Response> onRequest(RequestContext context) async {
  final pool = context
      .read<
        MySQLConnectionPool
      >(); // melihat isimysqlconnection pool dan bisa menggunakannya

  // GET untuk Lihat Request
  if (context.request.method == HttpMethod.get) {
    try {
      final result = await pool.execute('''
        SELECT L.*, U.Nama_lengkap, T.Nama_tingkatan, T.Harga_bulanan
        FROM Langganan_Pengguna L
        JOIN Pengguna U ON L.Id_pengguna = U.Id_pengguna
        JOIN Tingkatan_Membership T ON L.Id_tingkatan = T.Id_tingkatan
        WHERE L.Status = 'menunggu_verifikasi'
      ''');
      return Response.json(
        body: {'data': result.rows.map((r) => r.assoc()).toList()},
      );
    } catch (e) {
      return Response.json(statusCode: 500, body: {'error': e.toString()});
    }
  }

  // POST untuk Verifikasi bisa Terima / Tolak
  if (context.request.method == HttpMethod.post) {
    try {
      final body = await context.request.json() as Map<String, dynamic>;
      final idLangganan = body['Id_langganan'];
      final aksi = body['Aksi']; // 'terima' atau 'tolak'

      if (idLangganan == null || aksi == null) {
        return Response.json(statusCode: 400, body: {'error': 'Data kurang'});
      }

      if (aksi == 'terima') {
        // jika terima buat membership nya Active & Perpanjang 30 Hari
        await pool.execute(
          '''
          UPDATE Langganan_Pengguna 
          SET Status = 'active', 
              Tanggal_mulai = NOW(), 
              Tanggal_kedaluwarsa = DATE_ADD(NOW(), INTERVAL 30 DAY)
          WHERE Id_langganan = :id
        ''',
          {'id': idLangganan},
        );
        return Response.json(body: {'message': 'Membership Diaktifkan!'});
      } else if (aksi == 'tolak') {
        // TOLAK: Set Expired (Hangus)
        await pool.execute(
          '''
          UPDATE Langganan_Pengguna 
          SET Status = 'expired'
          WHERE Id_langganan = :id
        ''',
          {'id': idLangganan},
        );
        return Response.json(body: {'message': 'Membership Ditolak.'});
      }

      return Response.json(
        statusCode: 400,
        body: {'error': 'Aksi tidak valid'},
      );
    } catch (e) {
      return Response.json(statusCode: 500, body: {'error': e.toString()});
    }
  }

  return Response(statusCode: 405);
}
