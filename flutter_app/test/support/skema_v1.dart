/// SQL skema versi 1 apa adanya dari commit 629857d, satu-satunya versi yang
/// pernah ada di riwayat Git sebelum migrasi. Jangan diperbarui: berkas ini
/// mewakili database di HP yang belum pernah di-upgrade.
const skemaV1 = [
  '''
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
      )''',
  '''
CREATE TABLE kos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        owner_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        alamat TEXT NOT NULL CHECK (length(trim(alamat)) BETWEEN 1 AND 240),
        kota TEXT NOT NULL CHECK (kota IN ('Denpasar','Badung','Gianyar','Tabanan','Buleleng','Jembrana','Klungkung','Bangli','Karangasem')),
        jenis TEXT NOT NULL CHECK (jenis IN ('Putra','Putri','Campur')),
        no_wa TEXT NOT NULL CHECK (length(no_wa) BETWEEN 10 AND 14 AND no_wa NOT GLOB '*[^0-9]*'),
        foto_path TEXT NULL,
        latitude REAL NOT NULL CHECK (latitude BETWEEN -9.0 AND -8.0),
        longitude REAL NOT NULL CHECK (longitude BETWEEN 114.4 AND 115.8),
        deskripsi TEXT NULL CHECK (deskripsi IS NULL OR length(deskripsi) <= 600),
        luas_kamar INTEGER NULL CHECK (luas_kamar IS NULL OR luas_kamar BETWEEN 1 AND 500),
        dibuat_pada TEXT NOT NULL
      )''',
  '''
CREATE TABLE kamar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE RESTRICT,
        nomor TEXT NOT NULL CHECK (length(trim(nomor)) BETWEEN 1 AND 20),
        tipe TEXT NOT NULL CHECK (length(trim(tipe)) BETWEEN 1 AND 40),
        harga INTEGER NOT NULL CHECK (harga > 0 AND harga <= 1000000000),
        fasilitas TEXT NOT NULL DEFAULT ''
      )''',
  '''
CREATE UNIQUE INDEX ux_kamar_kos_nomor ON kamar(kos_id, lower(trim(nomor)))''',
  '''
CREATE TABLE penghuni (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kamar_id INTEGER NOT NULL REFERENCES kamar(id) ON DELETE RESTRICT,
        user_id INTEGER NULL REFERENCES users(id) ON DELETE SET NULL,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        no_hp TEXT NOT NULL CHECK (length(no_hp) BETWEEN 10 AND 14 AND no_hp NOT GLOB '*[^0-9]*'),
        asal TEXT NOT NULL CHECK (length(trim(asal)) BETWEEN 1 AND 80),
        tanggal_masuk TEXT NOT NULL CHECK (tanggal_masuk GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        tanggal_keluar TEXT NULL CHECK (tanggal_keluar IS NULL OR (tanggal_keluar GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]' AND tanggal_keluar >= tanggal_masuk))
      )''',
  '''
CREATE UNIQUE INDEX ux_penghuni_kamar_aktif ON penghuni(kamar_id) WHERE tanggal_keluar IS NULL''',
  '''
CREATE UNIQUE INDEX ux_penghuni_user_aktif ON penghuni(user_id) WHERE user_id IS NOT NULL AND tanggal_keluar IS NULL''',
  '''
CREATE TABLE pembayaran (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
        bulan TEXT NOT NULL CHECK (bulan GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]' AND substr(bulan, 6, 2) BETWEEN '01' AND '12'),
        jumlah INTEGER NOT NULL CHECK (jumlah > 0 AND jumlah <= 1000000000),
        tanggal_bayar TEXT NOT NULL CHECK (tanggal_bayar GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
        nomor_kamar_snapshot TEXT NOT NULL,
        UNIQUE (penghuni_id, bulan)
      )''',
  '''
CREATE TABLE barang (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        penghuni_id INTEGER NOT NULL REFERENCES penghuni(id) ON DELETE RESTRICT,
        nama TEXT NOT NULL CHECK (length(trim(nama)) BETWEEN 1 AND 80),
        kategori TEXT NOT NULL CHECK (kategori IN ('Elektronik','Pakaian','Alat Makan','Lainnya')),
        jumlah INTEGER NOT NULL CHECK (jumlah >= 1),
        kondisi TEXT NOT NULL CHECK (kondisi IN ('Baik','Rusak')),
        tanggal_beli TEXT NOT NULL CHECK (tanggal_beli GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]')
      )''',
  '''
CREATE TABLE favorit (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE CASCADE,
        UNIQUE (user_id, kos_id)
      )''',
  '''
CREATE TABLE ulasan (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
        kos_id INTEGER NOT NULL REFERENCES kos(id) ON DELETE CASCADE,
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        komentar TEXT NOT NULL CHECK (length(trim(komentar)) BETWEEN 5 AND 600),
        dibuat_pada TEXT NOT NULL,
        UNIQUE (user_id, kos_id)
      )''',
  '''
CREATE INDEX ix_kos_owner ON kos(owner_id)''',
  '''
CREATE INDEX ix_kamar_kos ON kamar(kos_id)''',
  '''
CREATE INDEX ix_penghuni_kamar ON penghuni(kamar_id)''',
  '''
CREATE INDEX ix_penghuni_user ON penghuni(user_id)''',
  '''
CREATE INDEX ix_pembayaran_bulan ON pembayaran(bulan)''',
  '''
CREATE INDEX ix_barang_penghuni ON barang(penghuni_id)''',
  '''
CREATE INDEX ix_ulasan_kos ON ulasan(kos_id)''',
  '''
CREATE INDEX ix_favorit_user ON favorit(user_id)''',
];
