# Koswata — Flutter (Android)

Aplikasi pencarian kos Bali dan pencatatan kos (kamar, penghuni, pembayaran, barang) dengan tiga role — Pencari/Penghuni, Pemilik, Super Admin — memakai **SQLite lokal (sqflite)**. Widget Flutter native; tidak memakai WebView. Acuan UI: `../index.html` dan `../design.md`; acuan fungsi: `../prd.md`.

> Status 19 Desember 2026: `flutter analyze` bersih, **168 tes lulus**, build debug berhasil, dan alur utama dicek di emulator API 35. Belum dicek di HP fisik. Catatan bertanggal 3 Desember di bawah adalah riwayat.

## Versi lingkungan (aktual saat dibuat)

| Komponen | Versi |
| --- | --- |
| Flutter | 3.47.2 (channel stable) |
| Dart | 3.13.2 |
| Android | `compileSdk`/`targetSdk` 36, `minSdk` 24 (default Flutter 3.47) |

Dependensi utama (lihat `pubspec.yaml`/`pubspec.lock`): `sqflite ^2.4.6`, `path ^1.9.1`, `shared_preferences ^2.5.6`, `crypto ^3.0.8`, `intl ^0.20.3`, `url_launcher ^6.3.3`, `image_picker ^1.2.4`, `path_provider ^2.1.6`, `flutter_map ^8.3.2`, `latlong2 ^0.10.1`, `flutter_svg ^2.5.1`, `google_fonts ^9.0.0`, `flutter_localizations` (SDK). Dev: `sqflite_common_ffi ^2.4.7`.

## Menjalankan di HP Android

```powershell
cd flutter_app
flutter pub get
flutter run
```

Aktifkan *USB debugging* di HP dan sambungkan kabel. Database dibuat dan di-seed **sekali** saat aplikasi pertama dibuka (Splash). Untuk mengulang data contoh, hapus data aplikasi/uninstall — aplikasi tidak pernah menghapus database sendiri.

Internet diperlukan untuk tile peta OpenStreetMap dan membuka WhatsApp/Google Maps. Font DM Sans dan foto seed sudah dipaketkan di `assets/`.

## Akun demo

Semua akun demo memakai password **`temukos123`** (tersimpan di DB sebagai SHA-256 + salt).

> Nama aplikasi kini **Koswata**. Email demo, nama paket Dart (`temu_kos`), `applicationId` (`com.temukos.temu_kos`), dan file database (`temu_kos.db`) sengaja tidak diganti agar instalasi dan data yang sudah ada tetap berjalan.

| Role | Email | Kondisi untuk diuji |
| --- | --- | --- |
| Super Admin | `admin@temukos.id` | Dilindungi: tidak bisa dinonaktifkan/dihapus |
| Pemilik (terverifikasi) | `rani@temukos.id` | Kos Teduh (Denpasar), Kos Lumbung (Tabanan), Kos Bukit Asri (tanpa kamar → boleh dihapus) |
| Pemilik (terverifikasi) | `arif@temukos.id` | Kos Ruang (Badung), Kos Sela (Gianyar) |
| Pemilik (pending) | `kadek@temukos.id` | Kos Pesisir (Buleleng) tidak tampil di pencarian |
| Pemilik (ditolak) | `made@temukos.id` | Status ditolak + catatan penolakan |
| Pencari (penghuni aktif) | `alya@temukos.id` | Terhubung ke Kos Teduh A5, 12 barang, belum bayar bulan ini |
| Pencari (penghuni aktif) | `gede@temukos.id` | Kos Teduh A4, punya barang sendiri (uji isolasi barang) |
| Pencari | `nadia@temukos.id`, `dimas@temukos.id`, `ayu@temukos.id`, `rizky@temukos.id`, `sinta@temukos.id` | Penulis ulasan contoh |
| Pencari (nonaktif) | `yoga@temukos.id` | Login ditolak |

Data seed: 13 akun, 6 kos (5 kabupaten + 1 kos kosong), 21 kamar, 12 penghuni (10 aktif, 2 sudah keluar), pembayaran 3–6 bulan terakhir dengan 4 penghuni sengaja belum bayar bulan berjalan, 14 barang (semua kategori/kondisi), 12 ulasan, 2 pengajuan sewa (Nadia → Kos Teduh A1 menunggu; Sinta → Kos Ruang B3 ditolak). Tanggal seed relatif terhadap hari pertama aplikasi dibuka (zona Asia/Makassar).

## Struktur

```
lib/
├── main.dart                 MaterialApp, lokalisasi id_ID, lifecycle → refresh sesi
├── app/                      theme (token design.md), app_state (sesi, tab, versi data), root_gate (shell per role)
├── models/                   user, kos, kamar, penghuni, pembayaran, barang, ulasan
├── database/                 db_helper (tabel inti + pengajuan + tagihan + sewa_lanjutan, DB v5, guard aktor), *_dao, seed_data, app_exception
├── pages/
│   ├── auth/                 splash, login, register (satu alur)
│   ├── pencari/              shell, beranda (+card_deck), cari, detail kos, favorit, contact sheet
│   ├── penghuni/             kos saya, barang (list/detail/form)
│   ├── pemilik/              shell, dashboard, kos list/form, kamar, penghuni, pembayaran, belum bayar
│   ├── admin/                shell, dashboard, verifikasi, kelola user, kelola kos (+moderasi ulasan)
│   └── shared/               profil (+ status verifikasi pemilik)
├── widgets/                  ikon SVG HTML, tombol pil, sheet/toast, form field, empty state, nav 5 kolom, peta, kartu kos
└── utils/                    validators, formatters, clock (WITA), password (hash+salt), session, photo_storage
```

State: `AppState` (ChangeNotifier) + `AppScope` (InheritedNotifier). Setiap mutasi memanggil `bump()`, dan semua `DataLoader` memuat ulang dari SQLite — daftar, detail, dashboard, pencarian, dan admin membaca data relasional yang sama.

## Fitur yang diimplementasikan (ringkas)

- **Auth (AUTH-1..11):** registrasi pencari/pemilik, email ternormalisasi UNIQUE, password ≥ 6 (hash+salt), login + tampil/sembunyi password, Jelajahi kos dulu (tamu), sesi via `shared_preferences` yang divalidasi ulang ke DB saat startup & resume, logout, akun nonaktif ditolak, pemilik pending/rejected tetap masuk dengan info status.
- **Pemilik:** CRUD kos (foto galeri/kamera dikompres & disalin ke penyimpanan aplikasi, titik peta dengan batas Bali, WhatsApp 10–14 digit), CRUD kamar (nomor unik per kos tanpa beda kapital, status terhitung, hapus ditolak bila pernah dihuni), CRUD penghuni (hanya kamar kosong, pindah kamar dalam kos, penautan akun opsional, Penghuni Keluar, hapus ditolak bila punya pembayaran/barang), CRUD pembayaran (UNIQUE penghuni/bulan, snapshot nomor kamar, filter kos/bulan/nama, total mengikuti filter), Belum Bayar dengan prefill, dashboard bulan berjalan (WITA).
- **Pencari:** Beranda stack kartu (ketuk ganti, panah detail, hati favorit, sheet lokasi), Cari (nama/alamat, wilayah, tipe, harga & fasilitas dicocokkan pada kamar yang sama, urutan rating/harga), Detail Kos (statistik, fasilitas, kamar kosong, galeri, peta OSM + Google Maps, pengelola, ulasan, FAQ, kos lain, Hubungi WhatsApp), Favorit, ulasan (1 per akun/kos, ubah/hapus, pemilik tidak bisa mengulas).
- **Reservasi dan check-in (revisi 3 Desember 2026):** pengajuan berisi tanggal mulai, durasi 1–12 bulan, tanggal check-out otomatis, dan total sewa. Konfirmasi pemilik menahan kamar tanpa membuat penghuni; check-in eksplisit baru membuat hunian aktif dan tagihan. Reservasi bisa dibatalkan pencari/pemilik sebelum check-in. Database dimigrasikan secara aditif ke v3.
- **Tagihan Sewa:** pencari membukanya dari Kos Saya, pemilik dari Pembayaran atau Belum Bayar. Menampilkan periode, jatuh tempo, nominal, total dibayar, sisa, dan status lunas/sebagian/terlambat. Cicilan dicatat dengan memperbarui total pada satu catatan pembayaran per periode. Dashboard dan Belum Bayar memakai sisa tagihan.
- **Kos Saya & Barang:** selalu tampil; penghuni aktif melihat kos/kamar; CRUD barang dengan ringkasan `N barang (M unit)`, filter kategori (`DropdownButton`) dan kondisi (`ChoiceChip`), akses hanya lewat relasi aktif.
- **Super Admin:** dashboard per role, verifikasi pemilik (setujui/tolak + catatan + tanggal), kelola user (aktif/nonaktif, hapus dengan guard; hapus pencari melepas `penghuni.user_id`, menghapus favorit/ulasan), kelola kos (status tampil, moderasi ulasan, hapus dengan guard kamar).
- **Aturan data di lapisan DAO:** `PRAGMA foreign_keys = ON`, CHECK pada enum/nominal/koordinat/tanggal, partial UNIQUE index penghuni aktif per kamar & per akun, transaksi untuk mutasi berelasi, pemeriksaan role/kepemilikan setiap query (termasuk akses via ID), pesan Indonesia untuk pelanggaran constraint.

## Keterbatasan

- **Akun contoh hanya untuk demo.** Password semua akun contoh, termasuk admin, tertulis di README ini dan ikut di build rilis. Password disimpan sebagai SHA-256 + salt sesuai PRD, dan belum ada fitur ganti password. Jangan dipakai untuk data nyata.
- **Pembayaran dari database versi lama** diimpor sebagai tagihan lunas sebesar nominal tercatat. Nominalnya tidak bisa dikoreksi lebih tinggi dari angka itu.
- **Foto seed:** `assets/images/kos-teduh.jpg`, `kos-ruang.jpg`, `kos-sela.jpg` (1200 px, diunduh 27 Nov 2026 dari URL di `../assets/sources.md`) dipaketkan sehingga tampil offline. Bila file hilang, aplikasi mundur ke URL ilustrasi lalu placeholder. Foto ilustrasi bukan foto lokasi kos sebenarnya; Kos Lumbung dan Kos Pesisir memakai ulang foto yang sama.
- **Font:** DM Sans (400, 500, 600, 700) dipaketkan di `assets/fonts/` bersama lisensi OFL, dan unduhan `google_fonts` dimatikan di `main.dart`. Bobot lain perlu berkas baru dengan nama sesuai `google_fonts`.
- **Ikon aplikasi:** bentuknya ada di `android/app/src/main/res/drawable/ic_launcher_foreground.xml` dan warnanya di `values/colors.xml`. PNG di `mipmap-*` hanya untuk Android 7 dan harus diganti terpisah.
- **Peta:** pin dipindah dengan mengetuk lokasi baru (belum ada drag pin). Tile memerlukan internet; koordinat tetap bisa diisi manual.
- **Penambahan kecil di luar HTML:** field opsional *Deskripsi singkat* dan *Luas kamar* pada Form Kos (dibutuhkan konten Detail Kos), tautan *Hapus data penghuni*, tombol *Hapus Kos/Kamar* di sheet ringkasan, tautan *Lihat yang belum bayar* di Daftar Pembayaran, dan halaman Splash/Login/Registrasi baru — semuanya memakai pola komponen yang sama.
- Bagian *Di sekitar kos* tidak lagi memakai daftar jarak contoh (tidak ada di skema PRD); diganti catatan untuk menanyakan ke pengelola.
- Hanya satu perangkat; tidak ada backend, sinkronisasi, chat, atau pembayaran online. Pengajuan sewa bersifat lokal: pencari dan pemilik harus login bergantian di HP yang sama.

## Validasi 3 Desember 2026

Pengguna menyetujui validasi sebagai bagian empat pekerjaan penutup. Hasil ini memperbarui catatan belum diuji pada tahap sebelumnya. Analyze tidak menemukan issue; seluruh 50 tes lulus, termasuk aturan data, migrasi v2/v3/v4 ke v5, konflik periode, snapshot biaya, deposit, no-show, dan pemuatan ulang hasil pencarian. Build Android debug berhasil; APK tersedia di `build/app/outputs/flutter-apk/app-debug.apk`. Review visual/interaksi di HP belum dilakukan.

1. `flutter analyze`: **No issues found**.
2. `flutter test --reporter expanded`: **50 tes lulus**; SQLite memakai database uji/temp, tidak mereset database aplikasi.
3. Uji manual di HP sesuai daftar di `../handoff.md` bagian 10 (login/sesi, isolasi pemilik, kamar terisi, pembayaran ganda, guard hapus, penghuni keluar, favorit/ulasan/moderasi, restart aplikasi, foto kos tetap tampil, titik di luar Bali ditolak, perbandingan UI dengan HTML).


## Revisi alur sewa — 3 Desember 2026 (tahap pertama)

Revisi ini menggantikan aturan lama bahwa persetujuan langsung membuat penghuni.

1. Pencari mengajukan kamar kosong dengan tanggal mulai (hari ini hingga 90 hari), durasi 1–12 bulan, dan tanggal akhir otomatis. Akhir bersifat eksklusif: mulai 15 Desember selama satu bulan berarti check-out 15 Januari. Tanggal 29–31 disesuaikan ke hari terakhir bulan tujuan; setiap periode dihitung dari tanggal asal agar tidak bergeser terus.
2. Harga bulanan disalin saat pengajuan dan dipakai untuk kontrak/tagihan. Form menampilkan total sewa dasar; deposit, listrik/air, dan biaya tambahan belum dimodelkan, sehingga tetap dikonfirmasi langsung dengan pemilik.
3. Pemilik mengonfirmasi reservasi untuk periode yang sama; belum membuat penghuni atau tagihan. Satu akun hanya boleh memiliki satu pengajuan/reservasi terbuka. Kamar berstatus Direservasi, hilang dari pilihan kamar kosong, dan tidak bisa dipakai melalui form penghuni manual atau dihapus. Pengajuan lain untuk kamar tersebut ditolak.
4. Pencari atau pemilik bisa membatalkan reservasi sebelum check-in untuk melepas kamar. Check-in hanya tersedia mulai tanggal awal dan sebelum akhir kontrak. Pemilik mengonfirmasi kedatangan; tanggal check-in aktual disimpan terpisah dari awal kontrak. Jika datang terlambat, periode dan biaya tetap mengikuti reservasi.
5. Check-in membuat penghuni aktif, menautkan akun, serta membuat satu tagihan untuk setiap bulan kontrak dalam satu transaksi. Jatuh tempo sama dengan awal masing-masing periode. Kunci bulan adalah bulan awal periode; tampilan form pembayaran menggunakan rentang tanggal lengkap. Harga/label kamar pada tagihan merupakan snapshot.
6. Pembayaran tetap satu catatan per penghuni/periode; nominal adalah total uang yang sudah diterima. Pembayaran sebagian menyisakan tagihan, tidak boleh melebihi nominal tagihan. Cicilan berikutnya memperbarui total di catatan yang sama; belum ada riwayat transaksi cicilan terpisah. Mengubah/menghapus pembayaran menghitung ulang sisa, dashboard, dan Belum Bayar.
7. Tagihan dan pembayaran tetap bisa dilihat pencari setelah keluar selama akunnya masih tertaut. Penghuni dengan tagihan tidak bisa dihapus. Check-out membatalkan tagihan periode mendatang yang belum dibayar; periode yang sudah dimulai tidak diprorata, dan periode yang sudah dibayar tetap disimpan untuk penyelesaian langsung dengan pemilik.
8. Migrasi v2 → v3 tidak menghapus akun, hunian, barang, atau pembayaran. Pengajuan diterima lama yang sudah tertaut tetap tampil Sudah check-in. Penghuni lama/manual tanpa akhir kontrak memakai bulan kalender dan harga snapshot pada migrasi/pencatatan. Pembayaran lama diimpor sebagai tagihan lunas sebesar nominal tercatat karena harga kontrak historis tidak tersedia; hanya bulan berjalan yang dibuat baru jika belum ada tagihan. Tidak dibuat tunggakan historis yang tidak diketahui.

**Batas tahap ini:** kamar masih ditahan secara keseluruhan sampai check-in/pembatalan; belum menerima beberapa reservasi berurutan untuk kamar sama, pencarian berdasarkan tanggal, kedaluwarsa otomatis/no-show, perpanjangan kontrak, pengajuan keluar oleh penghuni, deposit, atau pengembalian dana. Akhir kontrak tidak otomatis mencatat check-out atau melepas kamar. Hunian dengan kontrak tidak dapat dipindah kamar atau diubah tanggal check-in-nya lewat form penghuni biasa; selesaikan hunian lalu buat reservasi baru. Penghuni lama/manual tetap menggunakan alur sebelumnya. Semua operasi tetap lokal satu perangkat.

**Review manual yang disarankan (belum dijalankan):**

1. Login Dimas, pilih kamar kosong, mulai hari ini dan durasi tiga bulan; periksa tanggal akhir serta total. Coba juga akhir bulan.
2. Login pemilik terkait, konfirmasi; pastikan kamar Direservasi, akun Dimas belum menjadi penghuni, dan tagihan belum ada.
3. Konfirmasi check-in; login Dimas untuk melihat Kos Saya dan tiga tagihan. Coba pengajuan mulai masa depan: check-in harus ditolak sebelum tanggalnya.
4. Catat pembayaran sebagian, periksa sisa di kedua role dan Belum Bayar; ubah total menjadi penuh, kemudian hapus catatan untuk melihat sisa kembali.
5. Batalkan reservasi lain dan pastikan kamar dapat diajukan kembali. Ubah harga kamar setelah pengajuan; tagihan kontrak harus tetap memakai harga pengajuan.
6. Pada salinan instalasi v2, buka versi baru dan periksa akun/hunian/pembayaran tetap ada. Restart dan cek tagihan tidak berganda. Setelah check-out, periksa riwayat tagihan pencari masih tersedia.

Implementasi ditinjau dari source saja. `flutter analyze`, `flutter test`, build, run, dan emulator **belum dijalankan**, sesuai preferensi pengguna. Skenario database diperbarui dan tes migrasi/akhir bulan ditambahkan untuk dijalankan ketika pengguna meminta.

## Tahap kedua — perpanjangan dan pengajuan keluar (3 Desember 2026)

- Penghuni membuka **Kos Saya → Perpanjangan & pengajuan keluar**. Form perpanjangan menampilkan tambahan 1–12 bulan, periode baru, harga kamar terbaru, dan total sebelum dikirim. Harga dikunci saat pengajuan; jika berubah ketika form masih terbuka, pengguna diminta membuka ulang form.
- Pemilik membuka **Dashboard → Kelanjutan Sewa**, atau tombol di **Penghuni**. Setujui/tolak dengan catatan; alasan penolakan wajib diisi. Persetujuan perpanjangan memperbarui akhir kontrak dan membuat tagihan tambahan dalam satu transaksi, tanpa mengubah tagihan lama. Tarif tambahan baru menjadi tarif hunian saat periodenya dimulai.
- Perpanjangan dimulai tepat pada akhir kontrak sebagai siklus tambahan baru. Untuk hunian lama/manual tanpa akhir kontrak, tambahan dimulai tanggal 1 bulan depan dan menjadi kontrak dengan akhir yang jelas. Perpanjangan harus diajukan dan disetujui sebelum akhir kontrak; kontrak lewat waktu diselesaikan langsung dengan pemilik melalui check-out dan sewa baru.
- Penghuni memilih rencana keluar dan catatan. Persetujuan rencana keluar **tidak** melepas kamar. Pemilik kemudian mengonfirmasi tanggal check-out aktual; tanggal boleh berbeda dari rencana, tetapi tidak boleh di masa depan atau sebelum check-in. Status hunian berakhir, kamar tersedia kembali, dan riwayat tetap tersimpan.
- Satu hunian hanya boleh memiliki satu pengajuan yang menunggu keputusan atau rencana keluar disetujui. Pengajuan menunggu dan rencana keluar disetujui dapat dibatalkan penghuni. Perpanjangan yang sudah disetujui menjadi bagian kontrak dan tidak dapat dibatalkan melalui tombol biasa.
- Aksi **Penghuni Keluar** yang lama tetap tersedia dan memakai proses check-out yang sama. Proses ini menuntaskan pengajuan keluar aktif, membatalkan perpanjangan yang masih menunggu, serta menghapus tagihan mendatang yang belum dibayar. Periode yang sudah dimulai tidak diprorata; tagihan yang sudah dibayar tetap disimpan, penyelesaian dana dilakukan langsung.
- Database **v4** menambahkan tabel `sewa_lanjutan` secara aditif. Tidak mengubah kontrak/tagihan lama saat migrasi. Akses dibatasi berdasarkan akun pemohon dan kepemilikan kos; riwayat pengajuan tetap dapat dibuka setelah check-out.

Review manual: pakai Dimas untuk sewa + check-in, ajukan perpanjangan dari Kos Saya, lalu setujui sebagai Rani. Periksa akhir baru dan tagihan tambahan. Ajukan keluar, setujui rencananya, pastikan kamar masih terisi, kemudian konfirmasi check-out aktual dan periksa riwayat. Alya dapat dipakai untuk alur hunian lama bulanan.

Tes aturan perpanjangan/keluar disiapkan di `test/sewa_lanjutan_test.dart`; tes migrasi v3 → v4 ditambahkan di `test/rental_migration_test.dart`. **Belum dijalankan**; analyze/build/run/emulator juga tidak dijalankan. Backend, pencarian berdasarkan tanggal, reservasi berurutan, kedaluwarsa otomatis, deposit/refund, dan riwayat transaksi cicilan tetap di luar tahap ini.


## Empat pekerjaan penutup — 3 Desember 2026

### 1. Validasi dan perbaikan

Analyze dan tes kini telah dijalankan atas permintaan pengguna. Warning lint dibersihkan, hasil lama tidak lagi ditampilkan ketika filter periode berubah, dan jumlah kamar reservasi tidak menggandakan kamar yang masih dihuni atau memiliki beberapa reservasi. Tes migrasi memastikan data lama tetap ada. Hasil lengkap ada di bagian Validasi terbaru.

### 2. Ketersediaan per periode

**Cari → Filter** menerima tanggal masuk dan durasi 1–12 bulan. Periode dibawa ke Detail Kos dan form pengajuan; Detail Kos juga menyediakan pemilih periode sendiri. Interval memakai batas akhir eksklusif: check-out 3 Januari dan check-in berikutnya 3 Januari tidak bertabrakan. Reservasi yang irisannya bertabrakan ditolak di DAO dan trigger SQLite. Persetujuan hanya menolak pengajuan lain yang beririsan, bukan semua tanggal pada kamar tersebut.

Hunian aktif tidak dianggap tersedia hanya karena akhir kontraknya tiba: perlu pengajuan keluar yang disetujui dengan tanggal rencana tidak melewati awal reservasi berikutnya. Hasil ditandai **tersedia sesuai jadwal**; check-in tetap menunggu penghuni sebelumnya benar-benar check-out. Rencana keluar tidak bisa ditarik jika sudah ada reservasi yang bergantung padanya; selesaikan/batalkan reservasi itu dahulu. Perpanjangan diperiksa ulang terhadap reservasi berikut saat diajukan dan disetujui. Penghuni dengan jadwal keluar disetujui boleh mengajukan kamar berikutnya, tetapi hanya satu pengajuan/reservasi terbuka per akun.

### 3. Biaya sewa dan deposit

**Pemilik → Kamar → Tambah/Ubah** menyediakan deposit sekali serta aturan listrik/air: termasuk, terpisah, atau konfirmasi ke pemilik. Detail kamar dan form pengajuan menampilkan sewa selama durasi, deposit sekali, total dasar, dan aturan utilitas sebelum dikirim. Utilitas terpisah mengikuti pemakaian/kesepakatan dan belum dimasukkan ke total. Harga dan aturan biaya disalin pada pengajuan; perubahan saat form terbuka meminta pengguna memuat ulang, dan perubahan setelah dikirim tidak mengubah kesepakatan tersebut.

Deposit tidak masuk tagihan bulanan. Setelah check-in, **Tagihan Sewa → Lihat catatan deposit** membuka catatan per hunian. Pemilik mengisi total kumulatif diterima/dikembalikan dan catatan kesepakatan; pencari hanya membaca hunian sendiri. Nominal diterima tidak boleh melebihi deposit yang disepakati dan pengembalian tidak boleh melebihi penerimaan. Riwayat tetap tersedia setelah check-out, tanpa transfer, potongan, atau refund otomatis. Dana yang diserahkan sebelum check-in diselesaikan langsung; pencatatan deposit di aplikasi tersedia setelah hunian dibuat. Perpanjangan tidak menagih deposit kedua kali.

### 4. Pembatalan dan tidak datang

Pencari/pemilik mengisi alasan ketika membatalkan pengajuan/reservasi. Pemilik dapat memilih **Catat tidak datang** mulai tanggal masuk yang disepakati, selama belum check-in. Status dan alasan disimpan; periode dilepas sehingga dapat dipesan kembali. Tidak ada denda atau pengembalian uang otomatis. Tidak datang bersifat keputusan manual, bukan kedaluwarsa otomatis pada pergantian hari.

### Migrasi dan batas pekerjaan

DB **v5** menambah rincian biaya, catatan deposit dan alasan/no-show; indeks satu reservasi per kamar diganti pemeriksaan irisan periode. Migrasi mempertahankan tagihan/pembayaran/kontrak, memberi deposit awal 0, dan aturan utilitas **konfirmasi** untuk data lama agar tidak mengarang biaya.

Empat pekerjaan ini menutup scope fitur. Backend/sinkronisasi, chat, pembayaran online, notifikasi, ekspor laporan, promo/AI, jadwal survei, laporan kerusakan, galeri banyak foto, serta otomatisasi denda/refund tidak ditambahkan. Review HP berikutnya fokus pada alur dan tata letak yang ada.

## Penyesuaian ketentuan tugas — 16 Desember 2026

- **Daftar Barang** memakai `ListView.builder`; header, total, dan filter menjadi item pertama sehingga tampilan tidak berubah. `DataLoader` mendapat parameter opsional `statusFrame` agar header tetap ada saat memuat atau error.
- **Model `Barang`** punya `fromJson()` dan `toJson()`. `fromMap()` untuk SQLite memakai `fromJson()` karena kuncinya sama.
- **Pesan error** pada `SelectField`, `DateField`, dan `MonthField` kini hilang setelah nilai valid dipilih. Berlaku untuk semua form yang memakainya.
- **Penyimpanan tetap SQLite**, sebagai pengembangan dari ketentuan `shared_preferences` + JSON, karena data saling berelasi. `shared_preferences` hanya menyimpan sesi login.
- **Validasi:** `flutter analyze` bersih, 55 tes lulus (5 baru di `test/barang_test.dart`), build debug berhasil, dan alur daftar serta form barang dicek di emulator API 35. Belum dicek di HP fisik.

## Perbaikan temuan Tinggi audit — 16 Desember 2026

- **Pindah kamar (8.1):** tarif kamar baru berlaku mulai tagihan bulan berikutnya. Tagihan sampai bulan berjalan diterbitkan dulu dengan tarif dan kamar lama. Deposit mengikuti kamar baru hanya bila belum ada deposit yang dicatat diterima; selain itu deposit tetap dan selisihnya disepakati langsung. Form Ubah Penghuni menjelaskan aturan ini saat kamar lain dipilih.
- **Data lama:** penghuni yang sudah dipindah sebelum perbaikan ini tetap memakai tarif lama. Tidak ada migrasi, karena tarif yang disepakati tidak dapat ditebak.
- **Kos Saya (6.1):** penghuni aktif melihat dan dapat membatalkan pengajuan hunian berikutnya, serta melihat satu keputusan terakhir sejak mulai tinggal.
- **Detail Kos (4.1):** posisi gulir tetap saat tanggal atau durasi diubah. Daftar kamar, jumlah, dan harga periode lama disembunyikan sampai data periode baru selesai dimuat (`DataLoader.keepOnDepsChange`).
- **Validasi:** `flutter analyze` bersih, 63 tes lulus (8 baru di `test/perbaikan_audit_test.dart`), build debug berhasil, dan ketiga alur dicek di emulator API 35. Belum dicek di HP fisik.

## Kunci rilis

Build rilis membaca `android/key.properties` dengan isi `storeFile` (relatif ke folder `android/`), `storePassword`, `keyAlias`, dan `keyPassword`. Tanpa berkas itu build memakai kunci debug komputer masing-masing, sehingga APK buatan anggota lain tidak bisa dipasang sebagai pembaruan. Simpan satu keystore kelompok di luar Git; `key.properties`, `*.jks`, dan `*.keystore` sudah diabaikan.

## Perbaikan temuan Sedang audit (versi 0.2.0)

- Akun penghuni dihubungkan lewat email lengkap. Pencari bisa memilih **Ini bukan hunian saya** di Kos Saya.
- Pemilik bisa membatalkan rencana keluar yang sudah disetujui; admin bisa memilih **Tinjau ulang** untuk pemilik yang ditolak.
- Form yang sudah diisi meminta konfirmasi sebelum ditutup. Isian Form Kos dipulihkan bila Android menutup aplikasi saat kamera atau galeri terbuka.
- **Validasi 16 Desember 2026:** `flutter analyze` bersih, **140 tes lulus**, build debug berhasil, dan alur utama dicek di emulator API 35. Belum dicek di HP fisik.

Rincian aturan dan sisa pekerjaan ada di `handoff.md` dan `AUDIT.md` pada root.

## Perbaikan temuan Rendah audit — 16 Desember 2026

- **Check-out:** lembar Penghuni Keluar menyebut sisa tagihan, deposit, dan tagihan yang akan dihapus sebelum dikonfirmasi.
- **Pengajuan Sewa:** pengajuan yang tanggal mulainya lewat diberi keterangan dan tidak bisa diterima. Reservasi yang seluruh periodenya lewat tidak lagi menahan kamar.
- **Pembayaran:** form memilih tunggakan terlama dan menolak nominal di atas tagihan sebelum disimpan. Belum Bayar membuka tagihan orang yang dipilih.
- **Cari dan Detail Kos:** urutan bawaan bernama "Nama A-Z". Tanggal dan durasi ikut terbawa ke kos lain, yang dibatasi empat dengan kota sama lebih dulu.
- **Penyimpanan:** foto kos baru disimpan sebagai nama berkas, dan foto lama tetap terbaca. Data aplikasi tidak ikut backup otomatis Android.
- **Muat ulang:** tab tersembunyi baru membaca database saat dibuka.
- **Validasi:** `flutter analyze` bersih, **167 tes lulus** (27 di `test/perbaikan_rendah_test.dart`), dan build debug berhasil.
