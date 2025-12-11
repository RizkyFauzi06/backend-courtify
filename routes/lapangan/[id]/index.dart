import 'dart:io';
import 'package:dart_frog/dart_frog.dart';
import 'package:mysql_client/mysql_client.dart';

Future<Response> onRequest(RequestContext context, String id) async {
  final pool = context.read<MySQLConnectionPool>();
  final idLapangan = int.tryParse(id);
  if (idLapangan == null) {
    return Response.json(
      statusCode: HttpStatus.badRequest,
      body: {'Error': 'id lapangan tidak ada'},
    );
  }

  // lihat lapangan sesuai ID / Detail lapangan seusai id
  if (context.request.method == HttpMethod.get) {
    try {
      final resultLapangan = await pool.execute(
        'SELECT * FROM `Lapangan` WHERE `Id_lapangan` = :id',
        {'id': idLapangan},
      );

      if (resultLapangan.rows.isEmpty) {
        return Response.json(
          statusCode: HttpStatus.notFound,
          body: {'error': 'Lapangan tidak ditemukan.'},
        );
      }

      var lapanganData = Map<String, dynamic>.from(
        resultLapangan.rows.first.assoc(),
      ); // menampilkan data lapangan sebagai map

      final resultFoto = await pool.execute(
        'SELECT `Id_foto`, `Url_foto` FROM `Foto_Lapangan` WHERE `Id_lapangan` = :id',
        {
          'id': idLapangan,
        }, // ambil id_foto dan url nya dari lapangan di mana id lapangan saat ini
      );

      final fotoList = resultFoto.rows
          .map((row) => Map<String, dynamic>.from(row.assoc()))
          .toList();
      lapanganData['foto_lapangan'] = fotoList;

      return Response.json(body: {'data': lapanganData});
    } catch (e) {
      print(e);
      return Response.json(
        statusCode: HttpStatus.internalServerError,
        body: {'error': 'Terjadi kesalahan server saat mengambil detail.'},
      );
    }
  }

  // Logika Update
  if (context.request.method == HttpMethod.put) {
    int? idPemilik;
    try {
      idPemilik = context.read<int>();
    } catch (_) {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Tidak ada data login / ID pemilik tidak ditemukan.'},
      );
    }

    try {
      final pemilikAsli = await _cekKepemilikan(pool, idLapangan, idPemilik);
      if (pemilikAsli == PemilikStatus.tidakDitemukan) {
        return Response.json(
          statusCode: 404,
          body: {'error': 'Lapangan tidak ditemukan.'},
        );
      }
      if (pemilikAsli == PemilikStatus.bukanPemilik) {
        return Response.json(
          statusCode: 403,
          body: {'error': 'Anda bukan pemilik sah dari lapangan ini.'},
        );
      }

      final body = await context.request.json() as Map<String, dynamic>;

      final namaLapangan = body['Nama_lapangan'] as String?;
      final tipeLapangan = body['Tipe_lapangan'] as String?;
      final alamat = body['Alamat'] as String?;
      final hargaPerJamRaw = body['Harga_per_jam'];
      final hargaPerJam = (hargaPerJamRaw is num)
          ? hargaPerJamRaw
          : num.tryParse(hargaPerJamRaw?.toString() ?? '');
      final deskripsi = body['Deskripsi'] as String?;
      final jamBuka = body['Jam_buka_operasional'] as String?;
      final jamTutup = body['Jam_tutup_operasional'] as String?;
      final latitude = body['Latitude'] as num?;
      final longitude = body['Longitude'] as num?;

      if (namaLapangan == null ||
          tipeLapangan == null ||
          alamat == null ||
          hargaPerJam == null) {
        return Response.json(
          statusCode: 400,
          body: {
            'error':
                'Nama_lapangan, Tipe_lapangan, Alamat, dan Harga_per_jam wajib diisi.',
          },
        );
      }
      await pool.execute(
        '''
        UPDATE `Lapangan` SET
          `Nama_lapangan` = :nama,
          `Tipe_lapangan` = :tipe,
          `Alamat` = :alamat,
          `Harga_per_jam` = :harga,
          `Deskripsi` = :deskripsi,
          `Jam_buka_operasional` = :jam_buka,
          `Jam_tutup_operasional` = :jam_tutup,
          `Latitude` = :lat,
          `Longitude` = :long
        WHERE `Id_lapangan` = :id_lapangan
        ''',
        {
          'nama': namaLapangan,
          'tipe': tipeLapangan,
          'alamat': alamat,
          'harga': hargaPerJam,
          'deskripsi': deskripsi,
          'jam_buka': jamBuka,
          'jam_tutup': jamTutup,
          'lat': latitude,
          'long': longitude,
          'id_lapangan': idLapangan,
        },
      );

      return Response.json(
        statusCode: 200,
        body: {'message': 'Lapangan berhasil diperbarui.'},
      );
    } catch (e) {
      print(e);
      if (e.toString().contains("Data truncated for column 'Tipe_lapangan'")) {
        return Response.json(
          statusCode: 400,
          body: {
            'error':
                'Tipe_lapangan tidak valid. Gunakan: Futsal, Mini Soccer, atau Sepak Bola.',
          },
        );
      }
      return Response.json(
        statusCode: 500,
        body: {'error': 'Terjadi kesalahan server saat memperbarui lapangan.'},
      );
    }
  }

  // --- Logika  DELETE (MENGHAPUS) ---
  if (context.request.method == HttpMethod.delete) {
    int? idPemilik;
    try {
      idPemilik = context.read<int>();
    } catch (_) {
      return Response.json(
        statusCode: 401,
        body: {'error': 'Tidak ada data login / ID pemilik tidak ditemukan.'},
      );
    }

    try {
      final pemilikAsli = await _cekKepemilikan(pool, idLapangan, idPemilik);
      if (pemilikAsli == PemilikStatus.tidakDitemukan) {
        return Response.json(
          statusCode: 404,
          body: {'error': 'Lapangan tidak ditemukan.'},
        );
      }
      if (pemilikAsli == PemilikStatus.bukanPemilik) {
        return Response.json(
          statusCode: 403,
          body: {'error': 'Anda bukan pemilik sah dari lapangan ini.'},
        );
      }

      await pool.execute('DELETE FROM `Lapangan` WHERE `Id_lapangan` = :id', {
        'id': idLapangan,
      });

      return Response.json(
        statusCode: 200,
        body: {'message': 'Lapangan berhasil dihapus.'},
      );
    } catch (e) {
      print(e);
      return Response.json(
        statusCode: 500,
        body: {'error': 'Terjadi kesalahan server saat menghapus lapangan.'},
      );
    }
  }

  // Jika metodenya bukan GET, PUT, atau DELETE
  return Response(statusCode: HttpStatus.methodNotAllowed);
}

// Fungsi

enum PemilikStatus { pemilikSah, bukanPemilik, tidakDitemukan }

Future<PemilikStatus> _cekKepemilikan(
  MySQLConnectionPool pool,
  int idLapangan,
  int idPemilikToken,
) async {
  final resultCek = await pool.execute(
    'SELECT `Id_pemilik` FROM `Lapangan` WHERE `Id_lapangan` = :id',
    {'id': idLapangan},
  );

  if (resultCek.rows.isEmpty) {
    return PemilikStatus.tidakDitemukan;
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

  if (idPemilikAsli != idPemilikToken) {
    return PemilikStatus.bukanPemilik;
  }

  return PemilikStatus.pemilikSah;
}
