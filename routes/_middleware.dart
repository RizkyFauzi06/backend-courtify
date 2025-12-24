import 'package:dart_frog/dart_frog.dart';
import 'package:dotenv/dotenv.dart';
import 'package:mysql_client/mysql_client.dart';

// Inisialisasi Global agar jalan sekali saat server nyala
final _env = DotEnv(includePlatformEnvironment: true)
  ..load(); // mendeclare _env dan membaca envirounment project
late final MySQLConnectionPool
    _pool; // mendeclare mysqlconnect sebagai _pool dan di isi nanti
bool _poolSudahDibuat =
    false; // ide agar fungsi membuat tabel dll hanya sekali saja jalanya

Handler middleware(Handler handler) {
  //
  return (context) async {
    try {
      if (!_poolSudahDibuat) {
        print(
          'Inisialisasi MySQL Connection Pool...',
        ); // ubah pool ke true jalan code di bawah

        // cek .env(envirounment)
        if (_env['DB_HOST'] == null ||
            _env['DB_USER'] == null ||
            _env['DB_NAME'] == null) {
          throw Exception('Konfigurasi database tidak lengkap di .env');
        }

        // Buat Pool Koneksi
        _pool = MySQLConnectionPool(
          host: _env['DB_HOST'] ?? '127.0.0.1',
          port: int.parse(_env['DB_PORT'] ?? '3306'),
          userName: _env['DB_USER'] ?? 'root',
          password: _env['DB_PASS'] ?? '',
          databaseName: _env['DB_NAME'] ?? 'test',
          maxConnections: 10,
        );

        // Buat Tabel kita buat atleast berurutan karena FK nya ngaruh

        // --- Tabel 1: Pengguna ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Pengguna` (
        `Id_pengguna` INT PRIMARY KEY AUTO_INCREMENT,
        `Nama_lengkap` VARCHAR(255) NOT NULL,
        `Email` VARCHAR(255) NOT NULL UNIQUE,
        `Nomor_handphone` VARCHAR(20),
        `Url_foto` TEXT,
        `Role` ENUM('Customer', 'Owner', 'Admin') NOT NULL DEFAULT 'Customer',
        `Akun_dibuat_pada` DATETIME NOT NULL,
        `Password_hash` TEXT NOT NULL
      );
    ''');

        // --- Tabel 2: Lapangan ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Lapangan` (
        `Id_lapangan` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_pemilik` INT NOT NULL,
        `Nama_lapangan` VARCHAR(255) NOT NULL,
        `Tipe_lapangan` ENUM('Futsal', 'Mini Soccer', 'Sepak Bola') NOT NULL,
        `Alamat` TEXT NOT NULL,
        `Latitude` DECIMAL(9, 6) NULL,
        `Longitude` DECIMAL(9, 6) NULL,
        `Deskripsi` TEXT NULL,
        `Harga_per_jam` DECIMAL(10, 2) NOT NULL,
        `Jam_buka_operasional` TIME NULL,
        `Jam_tutup_operasional` TIME NULL,
        FOREIGN KEY (`Id_pemilik`) REFERENCES `Pengguna` (`Id_pengguna`) ON DELETE RESTRICT
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 3: Foto_Lapangan ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Foto_Lapangan` (
        `Id_foto` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_lapangan` INT NOT NULL,
        `Url_foto` VARCHAR(255) NOT NULL,
        FOREIGN KEY (`Id_lapangan`) REFERENCES `Lapangan` (`Id_lapangan`) ON DELETE CASCADE
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 4: Ulasan
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `ulasan` (
        `Id_ulasan` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_lapangan` INT NOT NULL,
        `Id_pengguna` INT NOT NULL,
        `Rating` INT NOT NULL, 
        `Komentar` TEXT NULL,
        `Dibuat_pada` DATETIME NOT NULL,
        FOREIGN KEY (`Id_lapangan`) REFERENCES `Lapangan` (`Id_lapangan`) ON DELETE CASCADE,
        FOREIGN KEY (`Id_pengguna`) REFERENCES `Pengguna` (`Id_pengguna`) ON DELETE CASCADE
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 5: Tingkatan_Membership ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Tingkatan_Membership` (
        `Id_tingkatan` INT PRIMARY KEY AUTO_INCREMENT,
        `Nama_tingkatan` VARCHAR(100) NOT NULL,
        `Harga_bulanan` DECIMAL(10, 2) NOT NULL,
        `Persen_diskon` DECIMAL(5, 2) NOT NULL DEFAULT 0.00
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 6: Langganan_Pengguna ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Langganan_Pengguna` (
        `Id_langganan` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_pengguna` INT NOT NULL,
        `Id_tingkatan` INT,
        `Tanggal_mulai` DATETIME NOT NULL,
        `Tanggal_kedaluwarsa` DATETIME NOT NULL,
        UNIQUE KEY `unique_id_pengguna` (`Id_pengguna`),
        FOREIGN KEY (`Id_pengguna`) REFERENCES `Pengguna` (`Id_pengguna`) ON DELETE CASCADE,
        FOREIGN KEY (`Id_tingkatan`) REFERENCES `Tingkatan_Membership` (`Id_tingkatan`) ON DELETE SET NULL
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 7: Pengajuan_Owner ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Pengajuan_Owner` (
        `Id_pengajuan` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_pengguna` INT NOT NULL,
        `Status` ENUM('menunggu_persetujuan', 'disetujui', 'ditolak') NOT NULL DEFAULT 'menunggu_persetujuan',
        `Tgl_pengajuan` DATETIME NOT NULL,
        UNIQUE KEY `unique_id_pengguna` (`Id_pengguna`),
        FOREIGN KEY (`Id_pengguna`) REFERENCES `Pengguna` (`Id_pengguna`) ON DELETE CASCADE
      ) ENGINE=InnoDB;
    ''');

        // --- Tabel 8: Pemesanan (FIXED: Tambah kurung tutup ')' di ENUM) ---
        _pool.execute('''
      CREATE TABLE IF NOT EXISTS `Pemesanan` (
        `Id_pemesanan` INT PRIMARY KEY AUTO_INCREMENT,
        `Id_pengguna` INT,
        `Id_lapangan` INT,
        `Waktu_mulai` DATETIME NOT NULL,
        `Waktu_selesai` DATETIME NOT NULL,
        `Total_harga` DECIMAL(10, 2) NOT NULL,
        
        `Jumlah_dp` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
        `Sisa_pembayaran` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
        
        `Status` ENUM(
          'menunggu_pembayaran', 
          'menunggu_verifikasi', 
          'lunas', 
          'dibatalkan', 
          'selesai', 
          'kedaluwarsa'
        ) NOT NULL DEFAULT 'menunggu_pembayaran',
        
        `Batas_waktu_pembayaran` DATETIME NULL, 
        
        `Url_bukti_bayar` TEXT NULL,

        `Dibuat_pada` DATETIME NOT NULL,
        FOREIGN KEY (`Id_pengguna`) REFERENCES `Pengguna` (`Id_pengguna`) ON DELETE SET NULL,
        FOREIGN KEY (`Id_lapangan`) REFERENCES `Lapangan` (`Id_lapangan`) ON DELETE SET NULL
      ) ENGINE=InnoDB;
    ''');

        _poolSudahDibuat = true;
        print(
          'Inisialisasi Pool dan Semua Tabel Selesai.',
        ); // ubah _pool ke true biar ngak jalan lagi kodenya
      }

      final response = await handler(
        context
            .provide<MySQLConnectionPool>(
              () => _pool,
            ) // provide nilai _pool ke mysqlconnect biar bisa di
            .provide<DotEnv>(
              () => _env,
            ), // panggil di file lain. Begitu juga Env nya
      );

      return response;
    } catch (e, stacktrace) {
      print('[CRITICAL ERROR] Middleware Gagal: $e'); // baca error nya
      print(stacktrace);

      // Kembalikan JSON Error ke Flutter
      return Response.json(
        statusCode: 500,
        body: {
          'error': 'Server Error: Gagal Inisialisasi DB.',
          'details': e.toString(),
        },
      );
    }
  };
}
