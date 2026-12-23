import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import 'app_exception.dart';
import 'barang_dao.dart';
import 'favorit_dao.dart';
import 'kamar_dao.dart';
import 'kos_dao.dart';
import 'pembayaran_dao.dart';
import 'pengajuan_dao.dart';
import 'penghuni_dao.dart';
import 'seed_data.dart';
import 'ulasan_dao.dart';
import 'user_dao.dart';
import 'tagihan_dao.dart';
import 'sewa_lanjutan_dao.dart';
import 'deposit_dao.dart';
import '../utils/clock.dart';

/// Pembuka database SQLite tunggal dan akses ke seluruh DAO.
///
/// Skema PRD: tabel inti, reservasi, tagihan, kelanjutan sewa dan biaya (versi 5), FK aktif,
/// CHECK/UNIQUE, dan partial UNIQUE index. Seed dijalankan sekali di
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
        ulasan = UlasanDao(db),
        pengajuan = PengajuanDao(db),
        tagihan = TagihanDao(db),
        sewaLanjutan = SewaLanjutanDao(db),
        deposit = DepositDao(db);

  static const fileName = 'temu_kos.db';
  /// v1: inti. v2: pengajuan. v3: reservasi/tagihan. v4: kelanjutan. v5: periode/biaya.
  static const version = 5;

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
  final PengajuanDao pengajuan;
  final TagihanDao tagihan;
  final SewaLanjutanDao sewaLanjutan;
  final DepositDao deposit;

  /// Membuka (dan bila baru, membuat + seed) database.
  ///
  /// [factory] dan [path] dapat diganti pada pengujian (sqflite_common_ffi,
  /// `inMemoryDatabasePath`).
  static Future<AppDatabase> open({DatabaseFactory? factory, String? path}) async {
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
          await SeedData.run(db);
          await upgradeRentalSchema(db);
          await createSewaLanjutanSchema(db);
          await upgradeAvailabilitySchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          // Migrasi bertahap tanpa menghapus database pengguna.
          if (oldVersion < 2) await createPengajuanTable(db);
          if (oldVersion < 3) await upgradeRentalSchema(db);
          if (oldVersion < 4) await createSewaLanjutanSchema(db);
          if (oldVersion < 5) await upgradeAvailabilitySchema(db);
        },
        // Tanpa ini sqflite menurunkan nomor versi begitu saja, lalu migrasi
        // berikutnya gagal karena tabelnya sudah ada.
        onDowngrade: (db, oldVersion, newVersion) => throw const DatabaseTooNew(),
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

  /// v3: migrasi aditif; pengajuan diterima yang sudah memiliki penghuni tetap
  /// menjadi riwayat check-in. Tidak mengosongkan kamar atau menghapus data.
  static Future<void> upgradeRentalSchema(DatabaseExecutor db) async {
    await db.execute('ALTER TABLE pengajuan ADD COLUMN durasi_bulan INTEGER NOT NULL DEFAULT 1 CHECK (durasi_bulan BETWEEN 1 AND 12)');
    await db.execute('ALTER TABLE pengajuan ADD COLUMN akhir_sewa TEXT');
    await db.execute('ALTER TABLE pengajuan ADD COLUMN harga_sewa INTEGER CHECK (harga_sewa > 0)');
    await db.execute('ALTER TABLE penghuni ADD COLUMN akhir_sewa TEXT');
    await db.execute('ALTER TABLE penghuni ADD COLUMN kontrak_mulai TEXT');
    await db.execute('ALTER TABLE penghuni ADD COLUMN tagihan_mulai TEXT');
    await db.execute('ALTER TABLE penghuni ADD COLUMN harga_sewa INTEGER CHECK (harga_sewa > 0)');
    await db.execute('UPDATE penghuni SET harga_sewa = (SELECT harga FROM kamar WHERE kamar.id = penghuni.kamar_id)');
    await db.update('penghuni', {'tagihan_mulai': Clock.currentMonth()});
    final requests = await db.query('pengajuan');
    for (final p in requests) {
      await db.update('pengajuan', {'akhir_sewa': Clock.addMonths(p['rencana_masuk'] as String, 1)},
        where: 'id = ?', whereArgs: [p['id']]);
    }
    await db.execute('UPDATE pengajuan SET harga_sewa = (SELECT harga FROM kamar WHERE kamar.id = pengajuan.kamar_id)');
    // Pada v2, diterima tanpa penghuni hanya bisa berupa relasi yang terhapus.
    await db.execute("UPDATE pengajuan SET status = 'dibatalkan' WHERE status = 'diterima' AND penghuni_id IS NULL");
    await db.execute("CREATE UNIQUE INDEX ux_reservasi_kamar ON pengajuan(kamar_id) WHERE status = 'diterima' AND penghuni_id IS NULL");
    await db.execute("CREATE UNIQUE INDEX ux_pengajuan_aktif_user ON pengajuan(user_id) WHERE status = 'menunggu' OR (status = 'diterima' AND penghuni_id IS NULL)");
    await db.execute('''CREATE TABLE tagihan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
      bulan TEXT NOT NULL,
      mulai TEXT NOT NULL,
      selesai TEXT NOT NULL CHECK (selesai > mulai),
      jatuh_tempo TEXT NOT NULL,
      jumlah INTEGER NOT NULL CHECK (jumlah > 0 AND jumlah <= 1000000000),
      kamar_nomor TEXT NOT NULL,
      UNIQUE (penghuni_id, bulan)
    )''');
    // Harga sewa historis tidak tersedia pada v2. Catatan pembayaran yang ada
    // diimpor sebagai tagihan lunas; hanya bulan berjalan yang dibentuk baru.
    await db.execute('''INSERT INTO tagihan
      (penghuni_id, bulan, mulai, selesai, jatuh_tempo, jumlah, kamar_nomor)
      SELECT penghuni_id, bulan, bulan || '-01', date(bulan || '-01', '+1 month'),
        bulan || '-01', jumlah, nomor_kamar_snapshot FROM pembayaran''');
    await _createFirstBillsV3(db);
  }

  /// Tagihan pertama saat migrasi v3, dibekukan terpisah dari
  /// [TagihanDao.syncIn] agar perubahan logika tagihan tidak memakai kolom
  /// yang baru ada pada versi sesudahnya.
  static Future<void> _createFirstBillsV3(DatabaseExecutor db) async {
    final month = Clock.currentMonth();
    final from = '$month-01';
    final next = '${Clock.monthOffset(month, 1)}-01';
    final today = Clock.today();
    final people = await db.rawQuery('''SELECT ph.id, ph.tanggal_masuk, ph.tanggal_keluar, ph.harga_sewa, km.nomor
      FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id''');
    for (final p in people) {
      final masuk = p['tanggal_masuk'] as String;
      final keluar = p['tanggal_keluar'] as String?;
      final start = masuk.compareTo(from) > 0 ? masuk : from;
      if (start.compareTo(today) > 0 || (keluar != null && start.compareTo(keluar) >= 0)) continue;
      await db.rawInsert('''INSERT OR IGNORE INTO tagihan
        (penghuni_id, bulan, mulai, selesai, jatuh_tempo, jumlah, kamar_nomor)
        VALUES (?, ?, ?, ?, ?, ?, ?)''', [p['id'], month, start, next, start, p['harga_sewa'], p['nomor']]);
    }
  }

  /// v4 menyimpan penawaran perpanjangan dan rencana keluar, terpisah dari
  /// kontrak aktif dan tanggal check-out aktual.
  static Future<void> createSewaLanjutanSchema(DatabaseExecutor db) async {
    await db.execute('''CREATE TABLE sewa_lanjutan (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
      user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
      pemohon_nama TEXT NOT NULL,
      kos_nama_snapshot TEXT NOT NULL,
      kamar_nomor_snapshot TEXT NOT NULL,
      jenis TEXT NOT NULL CHECK (jenis IN ('perpanjangan', 'keluar')),
      status TEXT NOT NULL CHECK (status IN ('menunggu', 'disetujui', 'ditolak', 'dibatalkan', 'selesai')),
      mulai TEXT NOT NULL,
      selesai TEXT,
      durasi INTEGER NOT NULL DEFAULT 0,
      harga INTEGER NOT NULL DEFAULT 0,
      catatan TEXT CHECK (catatan IS NULL OR length(catatan) <= 300),
      alasan TEXT CHECK (alasan IS NULL OR length(alasan) <= 300),
      dibuat_pada TEXT NOT NULL,
      diputuskan_pada TEXT,
      keluar_aktual TEXT,
      CHECK ((jenis = 'keluar' AND selesai IS NULL AND durasi = 0 AND harga = 0)
        OR (jenis = 'perpanjangan' AND selesai IS NOT NULL AND selesai > mulai
          AND durasi BETWEEN 1 AND 12 AND harga > 0 AND harga <= 1000000000)),
      CHECK (status <> 'selesai' OR (jenis = 'keluar' AND keluar_aktual IS NOT NULL))
    )''');
    await db.execute("CREATE UNIQUE INDEX ux_sewa_lanjutan_aktif ON sewa_lanjutan(penghuni_id) WHERE status = 'menunggu' OR (jenis = 'keluar' AND status = 'disetujui')");
    await db.execute('CREATE INDEX ix_sewa_lanjutan_user ON sewa_lanjutan(user_id)');
  }

  static Future<void> upgradeAvailabilitySchema(DatabaseExecutor db) async {
    for (final table in ['kamar', 'pengajuan']) {
      await db.execute('ALTER TABLE $table ADD COLUMN deposit INTEGER NOT NULL DEFAULT 0 CHECK (deposit BETWEEN 0 AND 1000000000)');
      await db.execute("ALTER TABLE $table ADD COLUMN listrik TEXT NOT NULL DEFAULT 'konfirmasi' CHECK (listrik IN ('termasuk', 'terpisah', 'konfirmasi'))");
      await db.execute("ALTER TABLE $table ADD COLUMN air TEXT NOT NULL DEFAULT 'konfirmasi' CHECK (air IN ('termasuk', 'terpisah', 'konfirmasi'))");
    }
    await db.execute('ALTER TABLE pengajuan ADD COLUMN alasan_batal TEXT CHECK (alasan_batal IS NULL OR length(alasan_batal) <= 240)');
    await db.execute('ALTER TABLE pengajuan ADD COLUMN tidak_datang INTEGER NOT NULL DEFAULT 0 CHECK (tidak_datang IN (0, 1))');
    await db.execute('ALTER TABLE penghuni ADD COLUMN deposit_wajib INTEGER NOT NULL DEFAULT 0 CHECK (deposit_wajib BETWEEN 0 AND 1000000000)');
    await db.execute('ALTER TABLE penghuni ADD COLUMN deposit_diterima INTEGER NOT NULL DEFAULT 0 CHECK (deposit_diterima BETWEEN 0 AND deposit_wajib)');
    await db.execute('ALTER TABLE penghuni ADD COLUMN deposit_dikembalikan INTEGER NOT NULL DEFAULT 0 CHECK (deposit_dikembalikan BETWEEN 0 AND deposit_diterima)');
    await db.execute('ALTER TABLE penghuni ADD COLUMN deposit_catatan TEXT CHECK (deposit_catatan IS NULL OR length(deposit_catatan) <= 300)');
    await db.execute('DROP INDEX ux_reservasi_kamar');
    await db.execute('CREATE INDEX ix_reservasi_periode ON pengajuan(kamar_id, rencana_masuk, akhir_sewa)');
    for (final event in ['INSERT', 'UPDATE']) {
      await db.execute('''CREATE TRIGGER guard_reservasi_${event.toLowerCase()}
        BEFORE $event ON pengajuan
        WHEN NEW.status = 'diterima' AND NEW.penghuni_id IS NULL
        BEGIN
          SELECT RAISE(ABORT, 'Periode reservasi bertabrakan') WHERE NEW.akhir_sewa IS NULL OR NEW.akhir_sewa <= NEW.rencana_masuk
            OR EXISTS (SELECT 1 FROM pengajuan pj WHERE pj.id <> NEW.id AND pj.kamar_id = NEW.kamar_id
              AND pj.status = 'diterima' AND pj.penghuni_id IS NULL
              AND pj.rencana_masuk < NEW.akhir_sewa AND pj.akhir_sewa > NEW.rencana_masuk);
        END''');
    }
  }

  /// Skema inti, dibekukan pada v1 (ditambah tabel pengajuan v2). Jangan
  /// menambah kolom atau CHECK di sini: perangkat lama tidak akan
  /// memilikinya. Tulis perubahan sebagai migrasi versi baru.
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
    await createPengajuanTable(db);
  }

  /// Pengajuan sewa lokal (v2). Satu pengajuan `menunggu` per akun; saat
  /// check-in, penghuni dibuat dan `penghuni_id` diisi. Kamar yang dihapus
  /// ikut menghapus pengajuannya (kamar yang pernah dihuni tidak bisa dihapus).
  static Future<void> createPengajuanTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE pengajuan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        kamar_id INTEGER NOT NULL REFERENCES kamar(id) ON DELETE CASCADE,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        no_hp TEXT NOT NULL CHECK (length(no_hp) BETWEEN 10 AND 14 AND no_hp NOT GLOB '*[^0-9]*'),
        asal TEXT NOT NULL CHECK (length(trim(asal)) BETWEEN 1 AND 80),
        rencana_masuk TEXT NOT NULL CHECK (rencana_masuk GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        catatan TEXT NULL CHECK (catatan IS NULL OR length(catatan) <= 300),
        status TEXT NOT NULL DEFAULT 'menunggu' CHECK (status IN ('menunggu','diterima','ditolak','dibatalkan')),
        alasan_tolak TEXT NULL CHECK (alasan_tolak IS NULL OR length(alasan_tolak) <= 240),
        penghuni_id INTEGER NULL REFERENCES penghuni(id) ON DELETE SET NULL,
        dibuat_pada TEXT NOT NULL,
        diputuskan_pada TEXT NULL
      )''');
    await db.execute(
        "CREATE UNIQUE INDEX ux_pengajuan_user_menunggu ON pengajuan(user_id) WHERE status = 'menunggu'");
    await db.execute('CREATE INDEX ix_pengajuan_kamar ON pengajuan(kamar_id)');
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

/// Memastikan akun pencari pada sebuah pengajuan masih aktif. Berbeda dari
/// [requireActor], masalah pada akun orang lain tidak mengakhiri sesi pelaku.
Future<void> requireActiveSeeker(DatabaseExecutor db, int userId) async {
  final rows = await db.query('users',
      where: "id = ? AND role = 'pencari' AND status_aktif = 'aktif'", whereArgs: [userId], limit: 1);
  if (rows.isEmpty) {
    throw const DataException('Akun pencari sedang nonaktif. Tolak atau batalkan pengajuan ini, atau tunggu akunnya aktif kembali.');
  }
}

/// SQL: reservasi (alias `pj`) yang masih menahan kamar. Reservasi yang
/// periodenya sudah lewat tanpa check-in tidak lagi mengunci kamar.
String get sqlReservationHolds => """pj.status = 'diterima' AND pj.penghuni_id IS NULL
        AND COALESCE(pj.akhir_sewa, '9999-12-31') > '${Clock.today()}'""";

/// SQL: penghuni (alias `ph`) punya rencana keluar disetujui paling lambat
/// pada tanggal yang diikat ke satu parameter `?`.
const sqlExitPlannedBy = """EXISTS (SELECT 1 FROM sewa_lanjutan sl WHERE sl.penghuni_id = ph.id
        AND sl.jenis = 'keluar' AND sl.status = 'disetujui' AND sl.mulai <= ?)""";

/// SQL: kamar tanpa penghuni aktif dan tanpa reservasi yang masih berlaku.
String get sqlRoomIsEmpty =>
    '''NOT EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL)
      AND NOT EXISTS (SELECT 1 FROM pengajuan pj WHERE pj.kamar_id = km.id AND $sqlReservationHolds)''';

Future<void> ensureRoomUnreserved(DatabaseExecutor txn, int kamarId) async {
  final rows = await txn.rawQuery('SELECT 1 FROM pengajuan pj WHERE pj.kamar_id = ? AND $sqlReservationHolds LIMIT 1', [kamarId]);
  if (rows.isNotEmpty) throw const DataException('Kamar ditahan untuk reservasi. Batalkan reservasi sebelum memakai kamar ini.');
}
