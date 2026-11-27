# PRD: Aplikasi Manajemen & Pencarian Kos Bali

| | |
|---|---|
| **Nama kerja** | KosBali (dapat diganti) |
| **Jenis** | Proyek UAS, aplikasi mobile |
| **Platform** | Android (dijalankan langsung di HP) |
| **Stack** | Flutter 3.47.2 (stable), Dart, sqflite |
| **Tim** | 1 orang (dibantu Claude) |
| **Durasi** | 14 hari |
| **Versi dokumen** | 1.1 (27 November 2026) |

---

## 1. Ringkasan

KosBali adalah aplikasi mobile yang menggabungkan dua hal dalam satu database lokal:

1. **Sistem pencatatan kos** untuk pemilik: kamar, penghuni, dan pembayaran sewa bulanan.
2. **Platform pencarian kos khusus wilayah Bali** untuk pencari kos, yang membaca ketersediaan kamar langsung dari data pencatatan tersebut, sehingga pemilik tidak perlu input dua kali.

Aplikasi memiliki tiga role (Pemilik, Pencari/Penghuni, Super Admin) dan berjalan sepenuhnya secara lokal di satu perangkat. Tidak ada server, sinkronisasi antar-perangkat, maupun pembayaran online.

## 2. Latar Belakang dan Tujuan

**Latar belakang.** Tugas UAS meminta aplikasi pencatatan kamar, penghuni, dan pembayaran sewa untuk pemilik kos, dengan izin dosen untuk mengembangkan fitur dan scope. Pengembangan dipilih ke arah platform pencarian kos Bali karena data kamar kosong yang sudah tercatat otomatis bernilai sebagai informasi ketersediaan.

**Tujuan.**
1. Memenuhi 100% syarat minimal tugas dari dosen (lihat bagian 12).
2. Menambah nilai lewat platform pencarian kos, manajemen multi-role, dan pencatatan barang penghuni.
3. Menghasilkan aplikasi yang stabil dan siap didemokan di HP, dengan data contoh yang realistis.

**Bukan tujuan (non-goals).**
- Sinkronisasi data antar-perangkat atau backend online.
- Booking dan pembayaran online (payment gateway).
- Chat di dalam aplikasi (kontak lewat WhatsApp).
- Publikasi ke Play Store.

## 3. Pengguna dan Role

| Role | Deskripsi | Kebutuhan utama |
|---|---|---|
| **Pemilik kos** | Mengelola satu atau lebih kos | Mencatat kamar, penghuni, pembayaran; tahu siapa yang belum bayar; kosnya tampil di pencarian |
| **Pencari kos** | Pengguna umum yang mencari kos di Bali | Menemukan kamar kosong sesuai lokasi, harga, tipe, fasilitas; menghubungi pemilik; menyimpan favorit |
| **Penghuni** | Pencari yang akunnya dihubungkan pemilik ke data penghuni aktif | Mencatat barang pribadi di kos |
| **Super Admin** | Developer/pengelola platform | Memverifikasi pemilik, mengelola user dan kos |

Catatan: Penghuni bukan role terpisah di database. Ia adalah akun ber-role `pencari` yang terhubung ke baris di tabel `penghuni` (lewat `penghuni.user_id`), sehingga mendapat tab tambahan "Kos Saya".

## 4. Ruang Lingkup

### 4.1 Prioritas

| Prioritas | Cakupan | Target hari |
|---|---|---|
| **P0** | Fondasi: database, model, autentikasi, navigasi per role | 1-2 |
| **P1** | Modul Pemilik (seluruh syarat dosen), termasuk foto dan titik lokasi pada form kos | 3-6 |
| **P2** | Cari Kos, detail kos (peta lokasi, ulasan dan rating), favorit | 7-8 |
| **P2** | Kos Saya + modul Barang | 9-10 |
| **P3** | Modul Super Admin | 11-12 |
| **P4** | Finalisasi, data seed, pengujian, dokumentasi | 13-14 |

**Aturan pemotongan scope:** jika tertinggal, potong dari prioritas terendah. P0 dan P1 tidak boleh dikorbankan. Ulasan/rating, foto kos, dan peta tidak punya tahap sendiri: ketiganya dikerjakan menyatu dengan modul kos (P1) dan detail kos (P2).

## 5. Kebutuhan Fungsional

### 5.1 Autentikasi dan Akun (P0)

| ID | Kebutuhan |
|---|---|
| AUTH-1 | Pengguna dapat mendaftar sebagai **pencari** atau **pemilik** (nama, email, password). |
| AUTH-2 | Email harus unik dan berformat valid; password minimal 6 karakter. |
| AUTH-3 | Password disimpan dalam bentuk hash (SHA-256 + salt), tidak pernah plain text. |
| AUTH-4 | Akun pemilik baru berstatus `pending` sampai disetujui Super Admin. Pemilik `pending` dapat login tetapi kosnya tidak tampil di Cari Kos. |
| AUTH-5 | Sesi login disimpan (`shared_preferences`) sehingga tidak perlu login ulang. |
| AUTH-6 | Logout menghapus sesi dan kembali ke halaman login. |
| AUTH-7 | Akun Super Admin dibuat otomatis (seed) saat database pertama kali dibuat. |
| AUTH-8 | Navigasi setelah login ditentukan oleh role. |

### 5.2 Modul Pemilik (P1)

**Kos**

| ID | Kebutuhan |
|---|---|
| KOS-1 | CRUD kos: nama, alamat, kota/kabupaten (pilihan wilayah Bali), jenis (putra/putri/campur), nomor WhatsApp, foto utama, dan titik lokasi (latitude/longitude). |
| KOS-2 | Pemilik hanya melihat dan mengubah kos miliknya. |
| KOS-3 | Kos yang masih memiliki kamar tidak dapat dihapus; tampilkan pesan alasan. |
| KOS-4 | Foto utama kos dipilih dari galeri atau kamera (`image_picker`), dikompres, disalin ke penyimpanan aplikasi, dan path-nya disimpan di database. Tanpa foto, tampil placeholder. |
| KOS-5 | Titik lokasi dipilih dengan mengetuk peta pada form kos (penanda dapat dipindah). Koordinat divalidasi berada di wilayah Bali (lat -9.0 s/d -8.0, lng 114.4 s/d 115.8). |

**Kamar**

| ID | Kebutuhan |
|---|---|
| KMR-1 | CRUD kamar: kos, nomor kamar, tipe, harga per bulan, fasilitas. |
| KMR-2 | Nomor kamar unik dalam satu kos. |
| KMR-3 | Harga wajib angka valid lebih dari 0. |
| KMR-4 | **Status kamar (Kosong/Terisi) tidak disimpan**, melainkan dihitung: terisi jika ada penghuni dengan `tanggal_keluar IS NULL`. |
| KMR-5 | Daftar kamar dapat dicari (nomor/tipe) dan difilter (status, kos). |
| KMR-6 | Kamar yang pernah memiliki penghuni tidak dapat dihapus; tampilkan pesan alasan. |

**Penghuni**

| ID | Kebutuhan |
|---|---|
| PNG-1 | CRUD penghuni: nama, nomor HP, asal, tanggal masuk, kamar. |
| PNG-2 | Pilihan kamar pada form hanya menampilkan kamar yang **kosong**. |
| PNG-3 | Satu kamar hanya boleh memiliki satu penghuni aktif (divalidasi di aplikasi dan query). |
| PNG-4 | Fitur **Penghuni Keluar**: mengisi `tanggal_keluar` sehingga kamar kembali kosong tanpa menghapus riwayat. |
| PNG-5 | Pemilik dapat menghubungkan penghuni ke akun terdaftar (opsional). |
| PNG-6 | Penghuni yang memiliki riwayat pembayaran atau barang tidak dapat dihapus; tampilkan pesan alasan. |
| PNG-7 | Nomor HP harus berisi angka valid (10-14 digit). |

**Pembayaran**

| ID | Kebutuhan |
|---|---|
| BYR-1 | Catat pembayaran sewa per bulan: penghuni, bulan, jumlah, tanggal bayar. |
| BYR-2 | Satu penghuni tidak dapat membayar bulan yang sama dua kali (UNIQUE constraint di database + pesan ramah). |
| BYR-3 | Jumlah default terisi dari harga kamar, tetap dapat diubah; harus angka valid lebih dari 0. |
| BYR-4 | Halaman **Belum Bayar**: daftar penghuni aktif yang belum membayar bulan berjalan. |
| BYR-5 | Daftar pembayaran dapat difilter per bulan dan dicari berdasarkan nama penghuni. |
| BYR-6 | Pembayaran dapat diubah dan dihapus dengan dialog konfirmasi. |

**Dashboard Pemilik**

| ID | Kebutuhan |
|---|---|
| DSB-1 | Menampilkan jumlah kamar kosong, jumlah kamar terisi, dan total pembayaran bulan ini. |
| DSB-2 | Menampilkan jumlah penghuni yang belum membayar bulan ini (tautan ke halaman Belum Bayar). |
| DSB-3 | Seluruh angka dihitung hanya dari data milik pemilik yang login. |

### 5.3 Modul Pencari Kos (P2)

| ID | Kebutuhan |
|---|---|
| CRI-1 | Halaman **Cari Kos** menampilkan kos milik pemilik terverifikasi yang memiliki minimal satu kamar kosong. |
| CRI-2 | Pencarian berdasarkan nama atau alamat kos. |
| CRI-3 | Filter: kota/kabupaten, jenis kos, rentang harga, fasilitas. |
| CRI-4 | **Detail kos**: foto, info kos, peta lokasi, rata-rata rating, daftar kamar kosong beserta harga dan fasilitas, serta daftar ulasan. |
| CRI-5 | Tombol **Hubungi via WhatsApp** membuka WhatsApp dengan pesan awal otomatis. |
| CRI-6 | Pencari dapat menambah/menghapus kos dari **Favorit**; halaman Favorit menampilkan daftarnya. |
| CRI-7 | Pesan jelas jika hasil pencarian atau favorit kosong. |
| CRI-8 | Peta di detail kos menampilkan penanda lokasi (OpenStreetMap lewat `flutter_map`, tanpa API key); tombol "Buka di Google Maps" untuk navigasi. |
| CRI-9 | Kartu kos di Cari Kos menampilkan foto dan rata-rata rating; hasil dapat diurutkan berdasarkan rating atau harga termurah. |

**Ulasan dan Rating**

| ID | Kebutuhan |
|---|---|
| ULS-1 | Pencari dapat memberi ulasan pada sebuah kos: rating 1-5 bintang (wajib) dan komentar (wajib, minimal 5 karakter). |
| ULS-2 | Satu akun hanya boleh satu ulasan per kos (UNIQUE); ulasan sendiri dapat diubah dan dihapus dengan dialog konfirmasi. |
| ULS-3 | Pemilik tidak dapat mengulas kosnya sendiri. |
| ULS-4 | Rata-rata rating dan jumlah ulasan dihitung dari tabel ulasan, tidak disimpan. |
| ULS-5 | Pesan jelas jika sebuah kos belum memiliki ulasan. |

### 5.4 Kos Saya dan Barang (P2)

Tersedia untuk akun yang terhubung ke penghuni aktif.

| ID | Kebutuhan |
|---|---|
| BRG-1 | CRUD barang: nama, kategori (Elektronik, Pakaian, Alat Makan, Lainnya), jumlah, kondisi (Baik, Rusak), tanggal beli. |
| BRG-2 | **Daftar barang** menampilkan ringkasan di atas daftar dengan format `12 barang (27 unit)`. |
| BRG-3 | Filter kategori dengan **DropdownButton**; filter kondisi dengan **ChoiceChip**; pencarian nama. |
| BRG-4 | **Detail barang** menampilkan seluruh data beserta tombol ubah dan hapus. |
| BRG-5 | Validasi: nama wajib; jumlah angka bulat minimal 1; tanggal beli tidak boleh di masa depan. |
| BRG-6 | Penghuni hanya dapat mengakses barangnya sendiri. |
| BRG-7 | Halaman **Kos Saya** menampilkan info kos dan kamar yang dihuni. |

### 5.5 Modul Super Admin (P3)

| ID | Kebutuhan |
|---|---|
| ADM-1 | Dashboard: jumlah user per role, jumlah kos, jumlah pemilik menunggu verifikasi. |
| ADM-2 | **Verifikasi pemilik**: setujui atau tolak akun `pending`. |
| ADM-3 | **Kelola user**: lihat, cari, ubah status (aktif/nonaktif), hapus user. |
| ADM-4 | **Kelola kos**: lihat seluruh kos, cari, hapus kos bermasalah. |
| ADM-5 | User yang masih memiliki kos tidak dapat dihapus; kos yang masih memiliki kamar tidak dapat dihapus, dengan pesan alasan. |
| ADM-6 | Akun Super Admin tidak dapat dihapus atau dinonaktifkan. |
| ADM-7 | Admin dapat melihat dan menghapus ulasan yang tidak pantas dari halaman Kelola Kos. |

## 6. Aturan Bisnis (Ringkasan)

1. Status kamar selalu **dihitung** dari data penghuni aktif, tidak disimpan.
2. Satu kamar = maksimal satu penghuni aktif.
3. Hanya kamar kosong yang dapat dipilih saat menambah penghuni.
4. Satu penghuni = maksimal satu pembayaran per bulan.
5. Data master yang dipakai oleh data lain **tidak boleh dihapus**; aplikasi menampilkan alasannya:
   - kos berisi kamar, kamar pernah dihuni, penghuni punya pembayaran atau barang, user punya kos.
6. Pemilik hanya mengakses data kosnya; penghuni hanya mengakses barangnya.
7. Kos tampil di Cari Kos hanya jika pemiliknya terverifikasi dan ada kamar kosong.
8. Validasi dilakukan di form **dan** di lapisan database (constraint) sebagai pengaman kedua.

## 7. Model Data

```
users(id PK, nama, email UNIQUE, password_hash, salt, role, status, dibuat_pada)
kos(id PK, owner_id FK->users, nama, alamat, kota, jenis, no_wa, foto_path NULL,
    latitude, longitude)
kamar(id PK, kos_id FK->kos, nomor, tipe, harga, fasilitas, UNIQUE(kos_id, nomor))
penghuni(id PK, kamar_id FK->kamar, user_id FK->users NULL, nama, no_hp, asal,
         tanggal_masuk, tanggal_keluar NULL)
pembayaran(id PK, penghuni_id FK->penghuni, bulan 'YYYY-MM', jumlah, tanggal_bayar,
           UNIQUE(penghuni_id, bulan))
barang(id PK, penghuni_id FK->penghuni, nama, kategori, jumlah, kondisi, tanggal_beli)
favorit(id PK, user_id FK->users, kos_id FK->kos, UNIQUE(user_id, kos_id))
ulasan(id PK, user_id FK->users, kos_id FK->kos, rating, komentar, dibuat_pada,
       UNIQUE(user_id, kos_id))
```

Relasi utama: `users 1-N kos 1-N kamar 1-N penghuni 1-N pembayaran`, `penghuni 1-N barang`, dan `users N-N kos` lewat `favorit` dan `ulasan`.

Catatan teknis: aktifkan `PRAGMA foreign_keys = ON` saat membuka database; gunakan transaksi pada operasi yang menyentuh lebih dari satu tabel.

## 8. Daftar Halaman

| # | Halaman | Role |
|---|---|---|
| 1 | Login | Semua |
| 2 | Registrasi | Pencari, Pemilik |
| 3 | Dashboard Pemilik | Pemilik |
| 4 | Daftar Kos + Form Kos | Pemilik |
| 5 | Daftar Kamar | Pemilik |
| 6 | Form Kamar | Pemilik |
| 7 | Daftar Penghuni | Pemilik |
| 8 | Form Penghuni | Pemilik |
| 9 | Daftar Pembayaran | Pemilik |
| 10 | Form Pembayaran | Pemilik |
| 11 | Belum Bayar Bulan Ini | Pemilik |
| 12 | Cari Kos | Pencari |
| 13 | Detail Kos | Pencari |
| 14 | Favorit | Pencari |
| 15 | Kos Saya | Penghuni |
| 16 | Daftar Barang | Penghuni |
| 17 | Form Barang | Penghuni |
| 18 | Detail Barang | Penghuni |
| 19 | Dashboard Admin | Admin |
| 20 | Verifikasi Pemilik | Admin |
| 21 | Kelola User | Admin |
| 22 | Kelola Kos | Admin |
| 23 | Profil (+ logout) | Semua |

### Navigasi per role (BottomNavigationBar / NavigationBar)

- **Pemilik:** Dashboard · Kamar · Penghuni · Pembayaran · Profil (Kos dan Belum Bayar diakses dari halaman terkait)
- **Pencari:** Cari Kos · Favorit · Profil (+ **Kos Saya** bila terhubung ke penghuni aktif)
- **Super Admin:** Dashboard · Verifikasi · User · Kos

## 9. Kebutuhan Non-Fungsional

| Aspek | Kebutuhan |
|---|---|
| **Kinerja** | Daftar dan dashboard dimuat kurang dari 1 detik untuk data demo (sekitar 200 baris). |
| **Keamanan** | Password di-hash; akses data dibatasi berdasarkan role dan kepemilikan; query memakai parameter (bukan string concat) untuk mencegah SQL injection. |
| **Keandalan** | Constraint database sebagai pengaman validasi; migrasi skema menggunakan `onUpgrade` dengan nomor versi. |
| **Kegunaan** | Pesan error berbahasa Indonesia yang jelas; tampilan kosong (empty state) informatif; konfirmasi sebelum hapus; indikator loading. |
| **Kompatibilitas** | Android; diuji pada HP fisik milik pengembang. |
| **Maintainability** | Pola berulang (list, form, detail); pemisahan lapisan model, database, dan halaman. |
| **Lokalisasi** | Bahasa Indonesia; mata uang Rupiah (`Rp 1.500.000`); tanggal format `dd MMM yyyy`. |

## 10. Arsitektur Teknis

**Dependensi utama**

| Paket | Fungsi |
|---|---|
| `sqflite`, `path` | Database SQLite lokal |
| `shared_preferences` | Penyimpanan sesi login |
| `crypto` | Hash password |
| `intl` | Format tanggal dan Rupiah |
| `url_launcher` | Membuka WhatsApp dan Google Maps |
| `image_picker` | Memilih foto kos dari galeri/kamera |
| `path_provider` | Menyimpan foto di penyimpanan aplikasi |
| `flutter_map`, `latlong2` | Peta OpenStreetMap tanpa API key (butuh internet saat dipakai; izin `INTERNET` di AndroidManifest) |

**Struktur folder**

```
lib/
├── main.dart
├── models/          user.dart, kos.dart, kamar.dart, penghuni.dart,
│                    pembayaran.dart, barang.dart, favorit.dart, ulasan.dart
├── database/        db_helper.dart, user_dao.dart, kos_dao.dart, kamar_dao.dart,
│                    penghuni_dao.dart, pembayaran_dao.dart, barang_dao.dart,
│                    favorit_dao.dart, ulasan_dao.dart, seed_data.dart
├── pages/
│   ├── auth/        login_page.dart, register_page.dart
│   ├── pemilik/     dashboard, kos, kamar, penghuni, pembayaran, belum_bayar
│   ├── pencari/     cari_kos, detail_kos, favorit
│   ├── penghuni/    kos_saya, barang (list, form, detail)
│   ├── admin/       dashboard, verifikasi, kelola_user, kelola_kos
│   └── shared/      profil_page.dart
├── widgets/         empty_state, konfirmasi_dialog, kartu_ringkasan,
│                    peta_lokasi_picker, rating_bintang, dll.
└── utils/           validators.dart, formatters.dart, session.dart
```

## 11. Data Contoh (Seed)

Agar demo langsung terlihat hidup, database diisi saat pertama dibuat:

- 1 Super Admin, 3 pemilik (2 terverifikasi, 1 `pending`), 3 pencari (1 terhubung sebagai penghuni).
- 5 kos tersebar di Denpasar, Badung, Gianyar, Tabanan, dan Buleleng (Singaraja), campuran putra/putri/campur, masing-masing dengan koordinat dan foto contoh (disertakan di folder assets).
- 20-25 kamar dengan rentang harga dan fasilitas bervariasi, sebagian berpenghuni.
- Pembayaran beberapa bulan terakhir, dengan sebagian penghuni sengaja belum bayar bulan berjalan.
- 8-10 barang untuk akun penghuni contoh, mencakup semua kategori dan kondisi.
- 10-15 ulasan dari beberapa pencari dengan rating bervariasi.

Kredensial demo dicantumkan di README.

## 12. Pemetaan Syarat Dosen

| Syarat dosen | Pemenuhan |
|---|---|
| Flutter + Dart, jalan di emulator/HP | Dijalankan langsung di HP fisik |
| Minimal 6 halaman, bottom navigation | 23 halaman; bottom navigation per role |
| Halaman Dashboard | Dashboard Pemilik dan Dashboard Admin |
| sqflite, minimal 3 tabel, minimal 1 FK | 8 tabel, banyak FK |
| CRUD pada setiap data master | Kos, kamar, penghuni, pembayaran, barang, user |
| `Form` + `TextFormField` + validator | Semua form; field wajib dan angka tervalidasi |
| Pencarian/filter minimal 1 daftar | Kamar, penghuni, pembayaran, Cari Kos, barang, user |
| Dialog konfirmasi hapus; data terpakai tidak boleh dihapus + pesan alasan | Aturan bisnis nomor 5 |
| Pesan jelas jika daftar kosong | Widget `EmptyState` di seluruh daftar |
| Struktur folder terpisah | `models`, `pages`, `database`, dan lainnya |
| Satu repo Git, commit per modul | Satu repo; commit per modul/fitur (lihat bagian 14) |
| Tabel kamar, penghuni, pembayaran | Terpenuhi |
| Status kamar dari data penghuni | KMR-4 |
| Satu kamar satu penghuni aktif; hanya kamar kosong dipilih | PNG-2, PNG-3 |
| Satu penghuni tidak bayar bulan sama dua kali | BYR-2 |
| Daftar belum bayar bulan ini | BYR-4 |
| Dashboard: kamar kosong, terisi, total pembayaran bulan ini | DSB-1 |

## 13. Kriteria Penerimaan (Definition of Done)

Aplikasi dianggap selesai jika:

1. Seluruh kebutuhan P0 dan P1 lulus uji manual tanpa crash.
2. Skenario uji berikut berhasil:
   - Menambah penghuni ke kamar yang sudah terisi **ditolak** (kamar tidak muncul di pilihan).
   - Membayar bulan yang sama dua kali untuk penghuni yang sama **ditolak** dengan pesan jelas.
   - Menghapus kamar/penghuni/kos/user yang sudah terpakai **ditolak** dengan pesan alasan.
   - Setelah penghuni ditandai keluar, kamarnya muncul kembali di Cari Kos.
   - Pemilik A tidak dapat melihat data Pemilik B.
   - Pemilik `pending` tidak tampil di Cari Kos sampai disetujui admin.
   - Seluruh form menolak field kosong dan angka tidak valid.
   - Satu akun tidak dapat mengulas kos yang sama dua kali; pemilik tidak dapat mengulas kosnya sendiri.
   - Foto kos yang dipilih tetap tampil setelah aplikasi ditutup dan dibuka kembali.
   - Titik lokasi di luar wilayah Bali ditolak; peta di detail kos menampilkan penanda yang benar.
3. Aplikasi berjalan di HP dengan data seed tanpa perlu konfigurasi manual.
4. Repository Git memiliki riwayat commit per modul dan README berisi cara menjalankan serta akun demo.

## 14. Strategi Git

- Satu repo; branch `main` selalu bisa dijalankan.
- Satu commit (atau satu branch kecil) per modul/fitur dengan pesan konvensional:
  - `feat(db): skema 8 tabel dan seed data`
  - `feat(auth): login, registrasi, sesi, role`
  - `feat(kamar): CRUD kamar dengan status terhitung`
  - `feat(pembayaran): cegah pembayaran bulan ganda`
  - `fix(...)`, `docs(...)`, `refactor(...)` sesuai kebutuhan.
- Karena dikerjakan sendiri, sampaikan ke dosen bahwa pembagian per anggota disesuaikan menjadi pembagian per modul.

## 15. Risiko dan Mitigasi

| Risiko | Dampak | Mitigasi |
|---|---|---|
| Scope terlalu besar untuk 14 hari solo | Fitur wajib tidak selesai | Kerja berurutan P0 sampai P4; potong dari prioritas terendah; aplikasi selalu dalam kondisi bisa didemokan |
| Bug relasi dan aturan hapus | Dosen menguji bagian ini | Constraint di database + daftar skenario uji (bagian 13) |
| Migrasi skema berulang saat pengembangan | Data hilang, crash | Naikkan versi DB, atau uninstall aplikasi saat masih tahap pengembangan awal |
| Kebocoran data antar pemilik | Pelanggaran aturan akses | Semua query pemilik di-join lewat `kos.owner_id` |
| Konflik status kamar (disimpan vs dihitung) | Data tidak konsisten | Status tidak pernah disimpan, hanya dihitung |
| Kehabisan waktu untuk pengujian | Bug saat presentasi | Sisihkan hari 13-14 khusus pengujian, tanpa fitur baru |
| Peta butuh internet; izin foto/kamera berbeda tiap versi Android | Peta kosong atau foto gagal dipilih | Uji di HP sendiri sejak modul kos dikerjakan; tampilkan pesan jika tidak ada koneksi; tombol Google Maps sebagai cadangan |

## 16. Pengembangan Lanjutan (di Luar Scope)

- Backend online (Firebase/Supabase) agar data dapat diakses banyak perangkat.
- Booking dan pembayaran online.
- Galeri banyak foto per kos, serta moderasi ulasan yang lebih lengkap (laporan ulasan, balasan pemilik).
- Notifikasi pengingat tagihan.
- Laporan keuangan dan ekspor PDF/Excel.