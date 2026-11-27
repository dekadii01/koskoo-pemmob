import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import 'app_exception.dart';
import 'barang_dao.dart';
import 'favorit_dao.dart';
import 'kamar_dao.dart';
import 'kos_dao.dart';
import 'pembayaran_dao.dart';
import 'penghuni_dao.dart';
import 'seed_data.dart';
import 'ulasan_dao.dart';
import 'user_dao.dart';

/// Pembuka database SQLite tunggal dan akses ke seluruh DAO.
///
/// Skema mengikuti PRD bagian 7: delapan tabel, FK aktif, CHECK/UNIQUE, dan
/// partial UNIQUE index untuk penghuni aktif. Seed dijalankan sekali di
/// `onCreate`, sehingga restart tidak menambah ulang data yang dihapus.
class AppDatabase {
  AppDatabase._(this.db)
      : users = UserDao(db),
        kos = KosDao(db),
        kamar = KamarDao(db),
        penghuni = PenghuniDao(db),
        pembayaran = PembayaranDao(db),
        barang = BarangDao(db),
        favorit = FavoritDao(db),
        ulasan = UlasanDao(db);

  static const fileName = 'temu_kos.db';
  static const version = 1;

  static AppDatabase? _instance;

  /// Instance aktif. Hanya valid setelah [open] berhasil (dari Splash).
  static AppDatabase get instance {
    final value = _instance;
    if (value == null) throw StateError('Database belum diinisialisasi.');
    return value;
  }

  static bool get isOpen => _instance != null;

  final Database db;
  final UserDao users;
  final KosDao kos;
  final KamarDao kamar;
  final PenghuniDao penghuni;
  final PembayaranDao pembayaran;
  final BarangDao barang;
  final FavoritDao favorit;
  final UlasanDao ulasan;

  /// Membuka (dan bila baru, membuat + seed) database.
  ///
  /// [factory] dan [path] dapat diganti pada pengujian (sqflite_common_ffi,
  /// `inMemoryDatabasePath`).
  static Future<AppDatabase> open({DatabaseFactory? factory, String? path, bool seed = true}) async {
    if (_instance != null) return _instance!;
    final dbFactory = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await dbFactory.getDatabasesPath(), fileName);
    final database = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: version,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, v) async {
          await createSchema(db);
          if (seed) await SeedData.run(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          // Tempat migrasi bertahap. Jangan menghapus database pengguna.
          // Contoh: if (oldVersion < 2) await db.execute('ALTER TABLE ...');
        },
      ),
    );
    _instance = AppDatabase._(database);
    return _instance!;
  }

  /// Menutup koneksi (dipakai pengujian).
  static Future<void> close() async {
    final value = _instance;
    _instance = null;
    await value?.db.close();
  }

  static Future<void> createSchema(DatabaseExecutor db) async {
    const regions = "'Denpasar','Badung','Gianyar','Tabanan','Buleleng','Jembrana','Klungkung','Bangli','Karangasem'";
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        email TEXT NOT NULL UNIQUE CHECK (email = lower(trim(email)) AND length(email) BETWEEN 3 AND 120),
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('pencari','pemilik','admin')),
        status_aktif TEXT NOT NULL DEFAULT 'aktif' CHECK (status_aktif IN ('aktif','nonaktif')),
        status_verifikasi TEXT NULL CHECK (status_verifikasi IS NULL OR status_verifikasi IN ('pending','approved','rejected')),
        catatan_penolakan TEXT NULL CHECK (catatan_penolakan IS NULL OR length(catatan_penolakan) <= 240),
        diverifikasi_pada TEXT NULL,
        dibuat_pada TEXT NOT NULL,
        CHECK ((role = 'pemilik' AND status_verifikasi IS NOT NULL) OR (role <> 'pemilik' AND status_verifikasi IS NULL)),
        CHECK (role <> 'admin' OR status_aktif = 'aktif')
      )''');
    await db.execute('''
      CREATE TABLE kos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        alamat TEXT NOT NULL CHECK (length(trim(alamat)) BETWEEN 1 AND 240),
        kota TEXT NOT NULL CHECK (kota IN ($regions)),
        jenis TEXT NOT NULL CHECK (jenis IN ('Putra','Putri','Campur')),
        no_wa TEXT NOT NULL CHECK (length(no_wa) BETWEEN 10 AND 14 AND no_wa NOT GLOB '*[^0-9]*'),
        foto_path TEXT NULL,
        latitude REAL NOT NULL CHECK (latitude BETWEEN -9.0 AND -8.0),
        longitude REAL NOT NULL CHECK (longitude BETWEEN 114.4 AND 115.8),
        deskripsi TEXT NULL CHECK (deskripsi IS NULL OR length(deskripsi) <= 600),
        luas_kamar INTEGER NULL CHECK (luas_kamar IS NULL OR luas_kamar BETWEEN 1 AND 500),
        dibuat_pada TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE kamar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE RESTRICT,
        nomor TEXT NOT NULL CHECK (length(trim(nomor)) BETWEEN 1 AND 20),
        tipe TEXT NOT NULL CHECK (length(trim(tipe)) BETWEEN 1 AND 40),
        harga INTEGER NOT NULL CHECK (harga > 0 AND harga <= 1000000000),
        fasilitas TEXT NOT NULL DEFAULT ''
      )''');
    // Nomor kamar unik per kos setelah trim + tanpa membedakan kapitalisasi (KMR-2).
    await db.execute('CREATE UNIQUE INDEX ux_kamar_kos_nomor ON kamar(kos_id, lower(trim(nomor)))');
    await db.execute('''
      CREATE TABLE penghuni (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kamar_id INTEGER NOT NULL REFERENCES kamar(id) ON DELETE RESTRICT,
        user_id INTEGER NULL REFERENCES users(id) ON DELETE SET NULL,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        no_hp TEXT NOT NULL CHECK (length(no_hp) BETWEEN 10 AND 14 AND no_hp NOT GLOB '*[^0-9]*'),
        asal TEXT NOT NULL CHECK (length(trim(asal)) BETWEEN 1 AND 80),
        tanggal_masuk TEXT NOT NULL CHECK (tanggal_masuk GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        tanggal_keluar TEXT NULL CHECK (tanggal_keluar IS NULL OR (tanggal_keluar GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' AND tanggal_keluar >= tanggal_masuk))
      )''');
    // Satu penghuni aktif per kamar & satu relasi aktif per akun (PRD bagian 7).
    await db.execute('CREATE UNIQUE INDEX ux_penghuni_kamar_aktif ON penghuni(kamar_id) WHERE tanggal_keluar IS NULL');
    await db.execute(
        'CREATE UNIQUE INDEX ux_penghuni_user_aktif ON penghuni(user_id) WHERE user_id IS NOT NULL AND tanggal_keluar IS NULL');
    await db.execute('''
      CREATE TABLE pembayaran (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
        bulan TEXT NOT NULL CHECK (bulan GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]' AND substr(bulan, 6, 2) BETWEEN '01' AND '12'),
        jumlah INTEGER NOT NULL CHECK (jumlah > 0 AND jumlah <= 1000000000),
        tanggal_bayar TEXT NOT NULL CHECK (tanggal_bayar GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        nomor_kamar_snapshot TEXT NOT NULL,
        UNIQUE (penghuni_id, bulan)
      )''');
    await db.execute('''
      CREATE TABLE barang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        kategori TEXT NOT NULL CHECK (kategori IN ('Elektronik','Pakaian','Alat Makan','Lainnya')),
        jumlah INTEGER NOT NULL CHECK (jumlah >= 1),
        kondisi TEXT NOT NULL CHECK (kondisi IN ('Baik','Rusak')),
        tanggal_beli TEXT NOT NULL CHECK (tanggal_beli GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]')
      )''');
    await db.execute('''
      CREATE TABLE favorit (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE CASCADE,
        UNIQUE (user_id, kos_id)
      )''');
    await db.execute('''
      CREATE TABLE ulasan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE CASCADE,
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        komentar TEXT NOT NULL CHECK (length(trim(komentar)) BETWEEN 5 AND 600),
        dibuat_pada TEXT NOT NULL,
        UNIQUE (user_id, kos_id)
      )''');
    for (final sql in const [
      'CREATE INDEX ix_kos_owner ON kos(owner_id)',
      'CREATE INDEX ix_kamar_kos ON kamar(kos_id)',
      'CREATE INDEX ix_penghuni_kamar ON penghuni(kamar_id)',
      'CREATE INDEX ix_penghuni_user ON penghuni(user_id)',
      'CREATE INDEX ix_pembayaran_bulan ON pembayaran(bulan)',
      'CREATE INDEX ix_barang_penghuni ON barang(penghuni_id)',
      'CREATE INDEX ix_ulasan_kos ON ulasan(kos_id)',
      'CREATE INDEX ix_favorit_user ON favorit(user_id)',
    ]) {
      await db.execute(sql);
    }
  }
}

/// Pemeriksaan aktor dari DB pada setiap operasi yang dilindungi, sehingga
/// sesi lama di preferences tidak memberi akses setelah akun dinonaktifkan,
/// dihapus, atau berganti role.
Future<AppUser> requireActor(DatabaseExecutor db, int actorId, {Set<String>? roles}) async {
  final rows = await db.query('users', where: 'id = ?', whereArgs: [actorId], limit: 1);
  if (rows.isEmpty) throw const SessionInvalid();
  final user = AppUser.fromMap(rows.first);
  if (!user.isActive) throw const SessionInvalid('Akunmu sedang dinonaktifkan. Hubungi admin.');
  if (roles != null && !roles.contains(user.role)) throw const AccessDenied();
  return user;
}

/// SQL: kamar tanpa penghuni aktif.
const sqlRoomIsEmpty =
    'NOT EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL)';
