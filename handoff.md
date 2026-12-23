# Handoff — Konversi Koswata (dahulu Temu Kos) ke Flutter

Snapshot serah terima: **27 November 2026**.

## 1. Tujuan pengguna

Melanjutkan prototipe yang telah disetujui menjadi aplikasi Flutter native Android, dengan seluruh fungsi berdasarkan PRD berjalan memakai sqflite. Pertahankan UI yang sudah diiterasi. Login, Registrasi, dan Splash Screen akan dibuat bersama sebagai alur auth.

Dokumen ini adalah baseline sebelum konversi. Belum ada modul Flutter yang boleh dinyatakan selesai dari keberadaan UI HTML saja.

## 2. Berkas acuan

| Berkas | Peran |
| --- | --- |
| [prd.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/prd.md>) | PRD v1.2: fungsi target, skema, aturan bisnis, penerimaan |
| [design.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/design.md>) | Sistem visual terkini dan pola semua role |
| [index.html](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/index.html>) | Acuan visual/interaksi yang disetujui, termasuk template dinamis JavaScript |
| [CLAUDE.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/CLAUDE.md>) | Instruksi pelaksanaan untuk Claude Code |
| [assets/sources.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/assets/sources.md>) | Sumber foto aktif dan catatan aset lama |
| [reference-ui.html](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/reference-ui.html>) | Referensi awal Articles; bukan desain produk target |

Workspace saat serah terima: `C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS`. Inventaris yang dibaca berisi HTML, dokumentasi, dan assets; belum ada `pubspec.yaml` atau proyek Flutter. Saat mulai, periksa kembali karena pengguna mungkin sudah menambah berkas setelah dokumen ini dibuat.

Default proyek Flutter baru ditempatkan di `flutter_app/` agar acuan HTML tetap utuh. Jangan membuat proyek hanya karena membaca handoff; lakukan saat pengguna meminta pengerjaan konversinya.

## 3. Kondisi prototipe saat ini

- Satu file HTML dengan Tailwind Browser v4, DM Sans, SVG symbol, template JavaScript, dan hash routing.
- State/data contoh memakai array, Map/Set, serta localStorage. Beberapa state saling memengaruhi, misalnya kamar tersedia, total pembayaran, rating, dan keputusan admin.
- UI pencari/penghuni, pemilik, dan admin telah dibuat dan diiterasi. Login, Registrasi, Splash belum ada.
- Akses pemilik/admin melalui tombol demo di Profil. Akun dasar pencari bernama Alya Putri, pemilik preview Kak Rani; ini bukan autentikasi atau isolasi role yang sebenarnya.
- Foto seed dimuat dari URL eksternal, termasuk contoh Rukita. Foto dapat tidak termuat tanpa jaringan.
- Peta HTML menggunakan embed OpenStreetMap dan kontrol pemilihan lokal; Flutter harus menggunakan komponen peta native sesuai PRD.
- Aksi WhatsApp membuka aplikasi/URL eksternal dengan pesan awal; tidak mengirim pesan otomatis. Tidak ada sistem booking atau transfer uang.
- UI sudah mendapat persetujuan bertahap pengguna. Persetujuan itu tidak membuktikan seluruh logika bebas bug atau seluruh kriteria PRD lulus.

## 4. Pemetaan UI ke modul Flutter

Nama kelas di kolom target merupakan usulan struktur, bukan file yang sudah ada.

| UI HTML / hash utama | Target Flutter |
| --- | --- |
| `home-page` / `#home` | BerandaPage + FeaturedKosStack |
| `search-page` / `#search` | CariKosPage + filter sheet |
| `detail-page` / `#detail/:id` | DetailKosPage + galeri/peta/ulasan |
| `favorites-page` / `#favorites` | FavoritPage |
| `profile-page` / `#profile` | ProfilPage sesuai sesi/role |
| `my-kos-page` / `#my-kos` | KosSayaPage dengan guard penghuni |
| `items-page`, `item-detail-page`, `item-form-page` | BarangListPage, BarangDetailPage, BarangFormPage |
| `owner-page` / `#owner` | DashboardPemilikPage |
| `owner-homes-page`, `owner-kos-form-page` | KosListPage, KosFormPage |
| `owner-rooms-page`, `owner-room-form-page` | KamarListPage, KamarFormPage |
| `owner-residents-page`, `owner-resident-form-page` | PenghuniListPage, PenghuniFormPage + keluar sheet |
| `owner-payments-page`, `owner-payment-form-page` | PembayaranListPage, PembayaranFormPage |
| `owner-unpaid-page` | BelumBayarPage + prefill form pembayaran |
| `admin-page` / `#admin` | DashboardAdminPage |
| `admin-verification-page` | VerifikasiPemilikPage + detail/konfirmasi |
| `admin-users-page` | KelolaUserPage + detail/aksi status/hapus |
| `admin-homes-page` | KelolaKosPage + detail/moderasi ulasan |
| Belum ada | SplashPage, LoginPage, RegistrasiPage |

Gunakan parameter ID stabil dan repository sebagai sumber halaman. Tidak perlu meniru hash atau memecah HTML menjadi satu file per halaman sebelum konversi.

## 5. Keputusan desain final yang mudah terlewat

1. Aksen aktif **hitam putih**, bukan hijau/pink. Font DM Sans; foto tetap natural.
2. Lima menu per role. Pencari: Beranda, Cari, Kos Saya, Favorit, Profil. Pemilik: Dashboard, Kamar, Penghuni, Pembayaran, Profil. Admin: Dashboard, Verifikasi, User, Kos, Profil.
3. Semua menu rata tengah dalam lima kolom sama lebar; jangan menggeser item pertama/terakhir ke tepi. Menu ketiga tepat di tengah. Ikon Beranda/Dashboard berupa rumah.
4. Hanya bar utama pencari `main-navigation` sudah tanpa padding horizontal. Bar pemilik/admin masih memiliki padding horizontal konten. Jangan menggeneralisasi perubahan ini.
5. Beranda dan Cari terpisah. Tombol lokasi Beranda membuka sheet pilihan lokasi; stack berganti saat kartu diklik, sedangkan panah menuju Detail Kos.
6. Jangan mengembalikan blok Location/Picked for you yang ramai, baris “N kamar kosong · Mulai dari” di kartu, atau section Hitung biaya ngekosmu pada detail.
7. Detail Kos memakai tiga statistik rata tengah: luas kamar, kamar tersedia, ikon figur untuk tipe kos. Pertahankan konten detail yang sudah disetujui.
8. Foto kos harus kelas menengah yang nyaman. Aset premium lama tidak digunakan. Foto remote adalah ilustrasi, bukan bukti lokasi kos Bali yang sesungguhnya.
9. Bottom sheet, kartu, tombol pil, footer aksi, empty state, dan validasi mengikuti design.md. Auth baru mengadopsi sistem yang sama.
10. Status bar jam 9:41 pada HTML adalah dekorasi mockup. Flutter memakai sistem status bar/SafeArea perangkat, tidak menggambar ulang indikator iPhone sebagai bagian konten.

## 6. Gap implementasi yang wajib diselesaikan

| Area | Kondisi HTML | Target yang belum dibuktikan/diimplementasikan di Flutter |
| --- | --- | --- |
| Database | Array/localStorage dan snapshot | Model, delapan tabel, FK, CHECK/UNIQUE, index aktif, DAO/repository, transaksi, migrasi |
| Auth | Akun hardcode dan login/logout demo | Splash, registrasi, login, hash/salt, sesi, user aktif, guard role/deep link |
| Otorisasi | Scope sebagian lewat helper demo | Semua query/read/write dibatasi role dan kepemilikan pada lapisan data |
| Kos | Daftar/form pemilik; hapus admin | Seluruh CRUD termasuk hapus pemilik dengan guard, file foto persisten, peta native |
| Kamar | Daftar/form | Hapus kamar yang belum pernah dihuni, blokir yang memiliki riwayat; constraint nomor unik |
| Penghuni | Daftar/form/keluar | CRUD lengkap termasuk hapus aman; transaksi penempatan/keluar; satu penghuni aktif per kamar/akun |
| Pembayaran | Daftar/form/hapus/belum bayar | Persistensi relasional, pasangan penghuni/periode unik, snapshot nomor kamar, refresh agregat |
| Barang | List/detail/form/hapus | CRUD SQLite milik penghuni yang tepat; riwayat tidak hilang saat keluar |
| Admin | Keputusan/status/moderasi memakai localStorage dan penanda | Perubahan DB sungguhan, proteksi admin, guard FK, invalidasi sesi, propagasi pencarian |
| Favorit/ulasan | State browser dan data contoh | Relasi user/kos yang benar, UNIQUE, akses tamu, agregat rating setelah moderasi |
| Seed/aset | Beberapa kos dan foto remote | Seed koheren sesuai PRD, sekali saja; foto paket/lokal untuk demo offline |
| Feedback | Toast/sheet/inline error | Penanganan error DB, penyimpanan, izin foto, jaringan, sesi invalid |

CRUD yang belum memiliki semua tombol pada HTML tetap masuk scope PRD. Tambahkan aksi pada detail/menu dengan style yang sama; jangan menghilangkan kebutuhan hanya karena acuan visual belum menunjukkan tombolnya.

## 7. Titik perhatian model data

- Jangan gunakan satu field `status` untuk aktif/nonaktif sekaligus pending/approved/rejected.
- `activeOccupant` pada JavaScript adalah shortcut demo. Target SQL menghitung keterisian dari penghuni dengan tanggal_keluar NULL.
- ID kamar stabil. Mengganti nomor tidak mengganti identitas atau melepaskan penghuni/barang.
- Akun pencari opsional pada penghuni. Role tetap pencari; akses Kos Saya muncul dari relasi aktif. Tab tetap terlihat dengan empty state jika relasi tidak ada.
- Penghuni keluar tetap menjadi baris riwayat. Jangan hapus barang/pembayaran saat keluar.
- Jika akun pencari dihapus, set user_id pada penghuni menjadi NULL; kamar tidak otomatis kosong. Ikuti PRD untuk cleanup favorit/ulasan dengan transaksi.
- Pembayaran menyimpan snapshot nomor kamar untuk riwayat. Bulan sewa dan tanggal bayar adalah dua konsep berbeda.
- Belum Bayar memeriksa ketiadaan catatan pembayaran, bukan mengurangi nominal pembayaran dari harga sewa.
- Pencarian fasilitas/harga harus cocok pada kamar tersedia yang sama, bukan menggabungkan fasilitas dari kamar berbeda dalam satu kos.
- Rating/jumlah ulasan dihitung dari data yang masih ada, bukan disimpan sebagai angka tetap pada kos.
- Penghapusan yang ditolak memiliki pesan alasan; guard perlu diulang dalam transaksi/DAO.
- Tombstone localStorage dan signature moderasi pada HTML adalah mekanisme demo, bukan kewajiban meniru desain DB Flutter.

## 8. Data seed dan persistensi

Target PRD masih mencakup satu admin, pemilik terverifikasi/pending, pencari dengan salah satu relasi penghuni aktif, lima kos Bali, kamar beragam, pembayaran beberapa bulan, barang, dan ulasan. Jumlah HTML saat ini berbeda; perlu menambah seed Flutter agar cakupan target terpenuhi tanpa mengganti style/aset yang sudah disetujui.

Pastikan ada contoh untuk:

- Kos dengan kamar kosong dan terisi, serta kos milik pemilik pending yang tidak muncul di pencarian.
- Penghuni aktif dan yang sudah keluar; pembayaran lama tetap tampil.
- Penghuni belum bayar bulan berjalan dan pembayaran yang sudah tercatat.
- Kos kosong tanpa kamar untuk mencoba hapus yang diizinkan, serta data berelasi untuk mencoba penolakan.
- Barang dari semua kategori/kondisi dan ulasan yang dapat dimoderasi.

Simpan foto seed yang diperlukan sebagai assets; foto unggahan disalin ke direktori aplikasi, bukan bergantung pada temporary path. Data, foto, sesi, serta keputusan admin harus bertahan setelah aplikasi dibuka ulang. Database tidak di-seed ulang setiap startup.

Kunci localStorage HTML hanya untuk memahami state awal, **tidak perlu dimigrasikan otomatis** ke Android:

`temukos-demo-session`, `temukos-saved`, `temukos-reviews-v1`, `temukos-items-v1`, `temukos-owner-properties-v1`, `temukos-owner-rooms-v1`, `temukos-owner-residents-v1`, `temukos-owner-payments-v1`, `temukos-admin-verification-v1`, `temukos-admin-users-v1`, `temukos-admin-moderation-v1`.

## 9. Urutan pengerjaan yang disarankan

1. Baca acuan, petakan requirement ID ke modul, inventarisasi SDK, buat proyek native dan theme/widget bersama.
2. Implementasikan model, SQLite/schema/index, DAO/repository, seed sekali, formatter dan validator.
3. Implementasikan Splash/Login/Registrasi bersama session serta shell lima menu per role. Lanjutkan dengan sesi sungguhan, bukan tombol berpindah role demo.
4. Port alur pemilik: dashboard, kos, kamar, penghuni, pembayaran, belum bayar; lengkapkan semua CRUD/guard.
5. Port pencari: Beranda, Cari, Detail, Favorit, profil; guest dan login guard.
6. Port Kos Saya/Barang dengan relasi penghuni aktif yang benar.
7. Port admin: dashboard, verifikasi, user, kos, moderasi. Hubungkan ke data yang sama dan invalidasi state terkait.
8. Lengkapi aset/izin, error/empty/loading, README, akun demo, serta langkah penerimaan manual.

Ini urutan teknis konversi, bukan permintaan redesign atau pemotongan scope. Pengguna sebelumnya mengiterasi UI satu per satu; jika pengguna meminta pengerjaan bertahap lagi, ikuti instruksi tersebut.

## 10. Preferensi verifikasi dan review

Pengguna meminta tidak ada pengecekan otomatis dan ingin mereview sendiri. Jangan otomatis menjalankan analyze/test/build/run, emulator, atau browser test. Setup yang diperlukan untuk implementasi boleh dilakukan; setup bukan hasil uji.

Kriteria penerimaan PRD tetap harus dipenuhi dan belum boleh diberi label lulus tanpa bukti. Sediakan langkah manual yang mencakup:

- Login/sesi/logout, tamu, akun nonaktif, pemilik pending/rejected, dan deep link role lain.
- Isolasi Pemilik A/B dan barang antar penghuni.
- Duplikasi nomor kamar, dua penghuni aktif pada kamar yang sama, akun ganda pada penghuni aktif.
- Pembayaran penghuni/periode ganda, nominal/tanggal invalid, perubahan/hapus yang memperbarui Belum Bayar.
- Guard hapus kos/kamar/penghuni/user dan proteksi admin.
- Penghuni keluar, relasi akun dilepas, kamar tersedia lagi, serta riwayat tetap ada.
- Favorit/ulasan/moderasi dan perhitungan rating.
- Restart aplikasi: data, foto, sesi, keputusan admin, dan penghapusan tetap konsisten.
- Perbandingan UI dengan acuan, safe area, keyboard, reduced motion, akses peta/WhatsApp/foto.

Jika pengguna kemudian meminta pengujian, jalankan pemeriksaan yang relevan dan catat hasil sebenarnya. Jangan menyatakan UI atau fungsi sudah lolos hanya karena pengguna menyetujui screenshot prototipe.

## 11. Catatan progres untuk dilanjutkan

| Modul | Status saat serah terima |
| --- | --- |
| UI HTML dan dokumentasi | Ada; sudah mendapat persetujuan desain bertahap |
| Proyek/theme/widget Flutter | Diimplementasikan, belum diuji (27 Nov 2026) |
| SQLite/model/repository/migrasi | Diimplementasikan, belum diuji |
| Splash/Login/Registrasi/session | Diimplementasikan, belum diuji |
| Fungsi modul pemilik di Flutter | Diimplementasikan, belum diuji |
| Fungsi pencari/penghuni di Flutter | Diimplementasikan, belum diuji |
| Fungsi admin di Flutter | Diimplementasikan, belum diuji |
| Pengujian Flutter/HP | Belum dijalankan (tes disiapkan di `flutter_app/test/`) |

Saat melanjutkan, ubah status per modul menjadi direncanakan/diimplementasikan/belum diuji/terverifikasi beserta bukti yang tersedia. Catat file yang diubah, requirement yang dipenuhi, blocker nyata, dan langkah berikutnya. Jangan mencentang selesai untuk seluruh konversi ketika masih memakai mock data sebagai pengganti SQLite.

## 11a. Log progres konversi Flutter (27 November 2026)

Proyek dibuat di `flutter_app/` (Flutter 3.47.2 stable, Dart 3.13.2; `flutter create --platforms android`). Belum ada pengecekan otomatis yang dijalankan (sesuai preferensi pengguna).

| Modul | Status | Catatan |
| --- | --- | --- |
| Setup proyek, dependensi, AndroidManifest (INTERNET, queries) | Diimplementasikan, belum diuji | `pubspec.yaml` mencatat versi |
| Tema, ikon SVG HTML, widget bersama (sheet, toast, form field, empty state, footer, nav 5 kolom) | Diimplementasikan, belum diuji | `lib/app`, `lib/widgets` |
| SQLite: 8 tabel, FK, CHECK, UNIQUE, partial index, DAO + guard role/kepemilikan, seed sekali | Diimplementasikan, belum diuji | `lib/database` |
| Splash / Login / Registrasi / sesi / root gate per role | Diimplementasikan, belum diuji | `lib/pages/auth`, `lib/app` |
| Pencari: Beranda (stack), Cari + filter, Detail Kos (peta, galeri, ulasan, WhatsApp), Favorit | Diimplementasikan, belum diuji | `lib/pages/pencari` |
| Kos Saya + Barang (list/detail/form/hapus) | Diimplementasikan, belum diuji | `lib/pages/penghuni` |
| Profil (semua role) + status verifikasi pemilik | Diimplementasikan, belum diuji | `lib/pages/shared` |
| Pemilik: dashboard, daftar/form kos (foto, peta), kamar, penghuni (keluar, tautan akun, hapus), pembayaran, belum bayar | Diimplementasikan, belum diuji | `lib/pages/pemilik` |
| Admin: dashboard, verifikasi, kelola user, kelola kos + moderasi ulasan | Diimplementasikan, belum diuji | `lib/pages/admin` |
| Tes unit/aturan data (validator, constraint, isolasi, guard hapus) | Ditulis, belum dijalankan | `test/validators_test.dart`, `test/database_rules_test.dart` |
| README (versi SDK, cara jalan, akun demo, keterbatasan) | Ditulis | `flutter_app/README.md` |

**Tidak ada perintah pemeriksaan yang dijalankan**: `flutter analyze`, `flutter test`, `flutter build`, `flutter run`, `dart format`, emulator, dan browser belum dipakai. Yang dijalankan hanya setup: `flutter create`, `flutter pub add`, `flutter pub get`. Kode ditinjau manual sehingga error kompilasi/tata letak masih mungkin ada.

### Keputusan implementasi yang perlu diketahui

- **State**: `AppState` (ChangeNotifier) + `AppScope`. Mutasi memanggil `bump()`; widget `DataLoader` memuat ulang dari SQLite. Tidak ada state bisnis di memori/preferences; preferences hanya menyimpan ID user sesi.
- **Guard**: setiap DAO memanggil `requireActor()` yang membaca ulang user dari DB (aktif + role). Query pemilik di-scope `kos.owner_id`; barang di-scope relasi aktif `penghuni.user_id`. Akses via ID ke data orang lain menghasilkan `AccessDenied` dan halaman "tidak tersedia".
- **Skema**: nomor kamar unik via index ekspresi `lower(trim(nomor))`; partial UNIQUE index penghuni aktif per kamar/akun; CHECK enum, nominal, koordinat Bali, format tanggal. Kolom tambahan opsional `kos.deskripsi`, `kos.luas_kamar`, `dibuat_pada` (dibutuhkan konten Detail Kos/admin).
- **Seed** di `onCreate` (sekali). Tanggal relatif hari pertama dibuka (WITA). Kepemilikan Kos Ruang dipindah ke pemilik "Arif Wibowo" agar seed memenuhi 3 pemilik (2 terverifikasi, 1 pending) + 1 pemilik ditolak tambahan.
- **Foto**: `asset:<kunci>` → `assets/images/kos-<kunci>.jpg` → URL ilustrasi prototipe → placeholder. Foto unggahan dikompres oleh `image_picker` (maks 1280 px, kualitas 78), disalin ke `getApplicationDocumentsDirectory()/kos_photos/`, file lama dibersihkan bila tidak dipakai. Foto seed `kos-teduh.jpg`, `kos-ruang.jpg`, `kos-sela.jpg` sudah diunduh (atas izin pengguna, 27 Nov 2026) ke `flutter_app/assets/images/`.
- **Navigasi**: shell per role dengan `IndexedStack` lima tab. Halaman turunan (Daftar Kos, Belum Bayar, daftar per kos) di-push tetapi tetap menampilkan nav pemilik; form & detail memakai footer aksi.
- **UI tambahan** (pola komponen sama): Splash/Login/Registrasi; field opsional Deskripsi & Luas kamar pada Form Kos; aksi Hapus Kos/Kamar di sheet ringkasan; tautan Hapus data penghuni; tautan Lihat yang belum bayar di Daftar Pembayaran; tombol demo lintas role di Profil dihapus (diganti sesi akun). Bagian "Di sekitar kos" tidak memakai daftar jarak contoh (tidak ada di skema).

### Revisi setelah review pengguna (27 November 2026)

- **Build release gagal** (dilaporkan pengguna): bentrok `Path` dari `latlong2` → import diubah menjadi `show LatLng`; `GoogleFonts.dmSansTextTheme` tidak kompatibel dengan `TextTheme` Flutter 3.47 (google_fonts 9 memakai paket `material_ui`) → tema memakai `fontFamily` DM Sans.
- **Detail Kos berat saat di-scroll**: `SingleChildScrollView` diganti `ListView` lazy; hero dan peta diberi `RepaintBoundary`; peta detail tetap dapat digeser/di-zoom atas permintaan pengguna (rotasi dimatikan; geseran yang dimulai di atas peta menggeser peta); `KosImage` mendecode gambar seukuran tampilan (`cacheWidth`). Tombol rating tetap menggulir ke ulasan secara bertahap.
- **Animasi stack Beranda ngebug**: kartu di `Stack` sebelumnya tanpa key sehingga state animasi tertukar saat urutan berubah → tiap kartu diberi `ValueKey(kosId)` + `RepaintBoundary`; rebuild data (mis. setelah favorit) tidak lagi membatalkan transisi yang sedang berjalan.
- **Padding kiri-kanan terlalu besar** (keputusan desain baru dari pengguna, menggantikan 20/24 px di design.md): `gutter()` konten menjadi 16 px untuk semua lebar; bottom bar pemilik/admin 8 px (`navGutter()`), bar pencari tetap 0 px; header/footer Detail Kos 16 px; isi bottom sheet 20 px. Stack Beranda dan hero Detail tetap 12 px. design.md sudah diperbarui dengan nilai ini; index.html tetap 20/24 px.
- **Animasi stack Beranda patah-patah & hanya ke kiri**: `card_deck.dart` ditulis ulang. Kartu depan kini mengikuti jari secara langsung (`AnimationController.unbounded`), keluar ke kiri atau kanan sesuai arah geseran, geseran pendek kembali dengan pegas, kartu belakang maju bertahap; frame animasi hanya mengubah transform (instance kartu tidak dibangun ulang). design.md bagian 9 diperbarui.
- **Nama aplikasi diganti menjadi Koswata** (permintaan pengguna): label Android, judul MaterialApp, splash, label sheet, profil, pesan error, README. Identitas teknis sengaja tidak diubah agar data/instalasi lama tetap jalan: nama paket Dart `temu_kos`, `applicationId` `com.temukos.temu_kos`, file DB `temu_kos.db`, email demo `@temukos.id`. Nama admin seed "Admin Koswata" hanya berlaku untuk database baru. prd.md, design.md, CLAUDE.md, dan assets/sources.md sudah memakai nama Koswata; hanya index.html yang masih memakai nama Temu Kos.
- **Splash beranimasi** (permintaan pengguna, menggantikan aturan "tanpa timer dekoratif"): intro ±1,6 detik — lingkaran hitam muncul dengan pantulan, garis rumah digambar, huruf "Koswata" naik bertahap, tagline muncul — berjalan paralel dengan inisialisasi DB; setelah keduanya selesai, konten membesar sedikit sambil memudar (520 ms) lalu halaman berikutnya fade-in. Reduced motion melewati animasi; error tetap menampilkan Coba lagi; indikator tipis muncul bila inisialisasi > 2,2 detik.
- Status: diperbaiki di kode, **belum diverifikasi ulang** di HP.

### Pengajuan sewa lokal (3 Desember 2026)

Keputusan pengguna: booking di dalam aplikasi, **lokal satu HP**, dengan **persetujuan pemilik**.

- DB versi 2: tabel `pengajuan` (+ partial UNIQUE satu pengajuan menunggu per akun) dibuat di `onCreate` dan lewat `onUpgrade` untuk instalasi lama; seed contoh hanya untuk database baru.
- `lib/database/pengajuan_dao.dart`, `lib/models/pengajuan.dart`; guard: pencari aktif, bukan penghuni aktif, kamar kosong, kos publik; keputusan hanya oleh pemilik kos tersebut. Terima = transaksi buat penghuni + tautkan akun + tolak otomatis pengajuan lain untuk kamar itu.
- UI: tombol *Ajukan sewa* di Detail Kos (`pengajuan_sheet.dart`), status/batal di Kos Saya, halaman *Pengajuan Sewa* pemilik (`pemilik/pengajuan_page.dart`) dari Dashboard & Daftar Penghuni. Hapus user pencari ikut menghapus pengajuannya.
- PRD 5.6 (PNJ-1..6), skema bagian 7, CLAUDE.md, README diperbarui. Tes ditambahkan di `test/database_rules_test.dart` (belum dijalankan).
- Status: diimplementasikan, **belum diuji**. Pembayaran tetap di luar aplikasi.

### Langkah berikutnya

1. Pengguna menjalankan `flutter analyze` dan memperbaiki/memberi tahu error yang muncul.
2. `flutter test` untuk tes yang sudah disiapkan.
3. Uji manual di HP sesuai bagian 10 dokumen ini; catat hasil sebenarnya di tabel di atas (ubah ke "terverifikasi" hanya dengan bukti).
4. Opsional: paketkan font DM Sans lokal agar tampil offline sejak pembukaan pertama.

## 12. Contoh instruksi awal untuk Claude Code

> Baca CLAUDE.md, handoff.md, prd.md, design.md, dan index.html. Konversikan Temu Kos menjadi Flutter native Android di flutter_app/ dengan seluruh fungsi PRD menggunakan sqflite. Pertahankan UI yang telah disetujui; buat Splash, Login, dan Registrasi sebagai satu alur auth. Kerjakan modul berurutan, implementasikan validasi/constraint/otorisasi dan persistensi, serta lengkapi CRUD yang belum ada di prototype. Jangan menjalankan pengecekan otomatis; saya akan mereview sendiri. Laporkan progres dan hal yang belum diuji dengan jujur.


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

Pengguna meminta kedua fitur diteruskan setelah tahap reservasi/check-in/tagihan. Status: diimplementasikan dari source, belum diuji. Bagian ini memperbarui batas tahap pertama yang sebelumnya menunda perpanjangan dan pengajuan keluar.

- DB dinaikkan **v3 → v4** dengan tabel `sewa_lanjutan`: tipe perpanjangan/keluar, status menunggu/disetujui/ditolak/dibatalkan/selesai, snapshot periode/harga/nama, tanggal keputusan dan keluar aktual. Partial UNIQUE membatasi satu pengajuan terbuka per penghuni; FK menjaga riwayat dan mengizinkan akun dihapus tanpa menghapus hunian.
- Model/DAO baru: `lib/models/sewa_lanjutan.dart`, `lib/database/sewa_lanjutan_dao.dart`. Seluruh operasi memeriksa akun/role, hunian aktif atau kepemilikan kos, dan menjalankan keputusan/check-out dalam transaksi.
- UI bersama `lib/pages/shared/sewa_lanjutan_page.dart` dapat dibuka pencari dari Kos Saya; pemilik dari Dashboard dan Daftar Penghuni. Ada form harga/periode, status, filter tindak lanjut/riwayat, pembatalan, keputusan dengan alasan, dan check-out aktual.
- Konfirmasi perpanjangan menambah 1–12 bulan dari akhir kontrak sebagai siklus baru; harga dikunci saat penghuni mengajukan. Tagihan tambahan dibuat atomik dan tagihan lama tetap. Hunian lama tanpa akhir mendapat kontrak tambahan mulai tanggal 1 bulan depan. Kontrak lewat waktu tidak diperpanjang melalui alur ini.
- `TagihanDao.syncIn` tidak lagi meregenerasi periode kontrak tetap memakai harga awal; tagihan kontrak dibuat saat check-in dan perpanjangan, sehingga tarif tambahan terjaga. Sewa pada Kos Saya mengikuti tarif periode yang telah mulai, tidak langsung berubah menjadi tarif tambahan masa depan.
- `PenghuniDao.checkoutIn` dipakai alur pengajuan baru dan Penghuni Keluar lama. Persetujuan keluar belum melepas kamar. Check-out aktual menutup relasi, menuntaskan pengajuan keluar, membatalkan perpanjangan menunggu, dan menyelaraskan tagihan. Belum ada prorata/refund otomatis.
- Riwayat pengajuan mencegah penghapusan penghuni. Perubahan kamar/akun/tanggal masuk ditolak selama pengajuan terbuka; keputusan tidak dapat diulang. Penghapusan akun mempertahankan snapshot dan riwayat untuk pemilik.

Review manual dan batas rinci ada di README bagian tahap kedua. Skenario uji baru mencakup harga terkunci, penolakan/pembatalan, isolasi akun/pemilik, checkout aktual vs rencana, integrasi checkout manual, hunian bulanan lama dan migrasi v3 → v4. Tes, analyze, build, run, emulator **tidak dijalankan** sesuai preferensi pengguna. Belum ada commit/push.


## Penutupan empat pekerjaan — 3 Desember 2026

Pengguna menyetujui validasi, ketersediaan per periode, rincian biaya, serta pembatalan/tidak datang. Analyze dan tes kini diizinkan untuk scope ini; catatan belum diuji sebelumnya merupakan riwayat tahap terdahulu.

- **Validasi:** analyze bersih; **50 tes lulus**. Lint dibersihkan dan `DataLoader` menghapus data lama ketika dependency periode berubah serta mengabaikan respons lama yang terlambat. Jumlah reservasi dihitung per kamar unik tanpa menggandakan hunian aktif. Build Android dicatat di README bagian Validasi terbaru; belum ada review langsung di HP.
- **Periode:** `database/availability.dart` dipakai pencarian, pengajuan, persetujuan, check-in, dan perpanjangan. Rentang setengah terbuka; hunian aktif memerlukan jadwal keluar disetujui agar dapat dijual untuk periode selanjutnya. Check-in tetap menolak kamar yang masih dihuni. Penarikan rencana keluar ditolak bila mengganggu reservasi yang sudah dikonfirmasi, termasuk sewa berikutnya milik akun tersebut.
- **Biaya/deposit:** `models/biaya_sewa.dart`, `database/deposit_dao.dart`, `pages/shared/deposit_page.dart`. Biaya diatur per kamar, disalin ke pengajuan, ditampilkan sebelum kirim; perubahan stale ditolak. Deposit dicatat setelah check-in sebagai total kumulatif manual, terpisah dari tagihan sewa. Tidak ada transaksi uang/refund otomatis.
- **Pembatalan/no-show:** alasan dari `pages/shared/cancellation_sheet.dart`; status Tidak datang berupa flag pada pembatalan agar skema status lama tetap kompatibel. Hanya pemilik terkait yang boleh menandai, mulai tanggal kedatangan, sebelum check-in. Alasan tampil di kedua role.
- **DB v5:** kolom aditif pada kamar/pengajuan/penghuni; indeks reservasi tunggal diganti indeks periode dan trigger penolak irisan. Migrasi v2/v3/v4 diuji ke versi terbaru. Deposit lama 0 dan utilitas konfirmasi; data sewa/pembayaran lama tetap. Belum ada commit/push.

README bagian Empat pekerjaan penutup memuat aturan dan lokasi menu. Scope fitur selesai pada empat pekerjaan ini; selanjutnya hanya review/perbaikan alur dan tata letak, tanpa menambah layanan backend atau modul lain.

## Penyesuaian ketentuan tugas — 16 Desember 2026

- **Daftar Barang** memakai `ListView.builder`; header, total, dan filter menjadi item pertama sehingga tampilan tidak berubah. `DataLoader` mendapat parameter opsional `statusFrame` agar header tetap ada saat memuat atau error.
- **Model `Barang`** punya `fromJson()` dan `toJson()`. `fromMap()` untuk SQLite memakai `fromJson()` karena kuncinya sama.
- **Pesan error** pada `SelectField`, `DateField`, dan `MonthField` kini hilang setelah nilai valid dipilih. Berlaku untuk semua form yang memakainya.
- **Penyimpanan tetap SQLite**, sebagai pengembangan dari ketentuan `shared_preferences` + JSON, karena data saling berelasi. `shared_preferences` hanya menyimpan sesi login.
- **Validasi:** `flutter analyze` bersih, 55 tes lulus (5 baru di `test/barang_test.dart`), build debug berhasil, dan alur daftar serta form barang dicek di emulator API 35. Belum dicek di HP fisik.
- Temuan lain dan urutan perbaikannya ada di `AUDIT.md`. Belum ada commit/push.

## Perbaikan temuan Tinggi audit — 16 Desember 2026

- **Pindah kamar (8.1):** tarif kamar baru berlaku mulai tagihan bulan berikutnya. Tagihan sampai bulan berjalan diterbitkan dulu dengan tarif dan kamar lama. Deposit mengikuti kamar baru hanya bila belum ada deposit yang dicatat diterima; selain itu deposit tetap dan selisihnya disepakati langsung. Form Ubah Penghuni menjelaskan aturan ini saat kamar lain dipilih.
- **Data lama:** penghuni yang sudah dipindah sebelum perbaikan ini tetap memakai tarif lama. Tidak ada migrasi, karena tarif yang disepakati tidak dapat ditebak.
- **Kos Saya (6.1):** penghuni aktif melihat dan dapat membatalkan pengajuan hunian berikutnya, serta melihat satu keputusan terakhir sejak mulai tinggal.
- **Detail Kos (4.1):** posisi gulir tetap saat tanggal atau durasi diubah. Daftar kamar, jumlah, dan harga periode lama disembunyikan sampai data periode baru selesai dimuat (`DataLoader.keepOnDepsChange`).
- **Validasi:** `flutter analyze` bersih, 63 tes lulus (8 baru di `test/perbaikan_audit_test.dart`), build debug berhasil, dan ketiga alur dicek di emulator API 35. Belum dicek di HP fisik.
- Belum ada commit/push.

## Perbaikan temuan Sedang audit — 16 Desember 2026

Semua temuan Sedang selesai kecuali 14.3 dan ditandai di `AUDIT.md`. Perubahan aturan:

- Akun pencari dihubungkan ke penghuni lewat email lengkap dan konfirmasi; daftar semua akun tidak lagi ditampilkan. Pencari bisa melepas tautan yang bukan dari pengajuannya.
- Koreksi tanggal masuk menyesuaikan tagihan; ditolak bila periode lama sudah dibayar atau beririsan dengan penghuni lain di kamar itu.
- Penghuni salah input bisa dihapus selama hanya punya tagihan yang belum dibayar.
- Hapus kamar ditolak bila ada pengajuan menunggu; hapus akun pencari ditolak bila ada reservasi.
- Pemilik bisa membatalkan rencana keluar yang sudah disetujui; admin bisa meninjau ulang pemilik yang ditolak.
- Database dari versi lebih baru ditolak tanpa diubah. `createSchema` dibekukan; perubahan skema lewat migrasi baru.

- Keyboard tidak muncul lagi setelah bottom sheet ditutup (`showAppSheet` melepas fokus lebih dulu). Masalah ini ditemukan saat cek emulator.

Tes:

- `test/migrasi_v1_test.dart`: upgrade dari skema v1 yang dibekukan (`test/support/skema_v1.dart`, dari commit `629857d`) ke v5, dibandingkan dengan instalasi baru.
- `test/aturan_akun_kos_test.dart`, `test/aturan_sewa_test.dart`, `test/perbaikan_sedang_test.dart`: aturan data dan akses.
- `test/tampilan_sedang_test.dart`: splash, kartu Beranda, Cari, pengajuan, konfirmasi form, `DataLoader`, dan aksi pembaca layar.
- Penyiapan bersama ada di `test/support/harness.dart`.

**Validasi:** `flutter analyze` bersih, 140 tes lulus, build debug berhasil. Dicek di emulator API 35: hubungkan dan lepas akun penghuni, konfirmasi buang isian, dashboard, Tinjau ulang, pemulihan isian dan foto Form Kos setelah Android menutup aplikasi, dan tab bawah yang bisa diketuk pembaca layar.

Tersisa:

- 14.3: Gradle sudah membaca `android/key.properties`, tetapi keystore kelompok belum ada. Sebelum itu APK rilis tetap memakai kunci debug.
- Belum dicek di HP fisik atau dengan TalkBack aktif. Batalkan rencana keluar, koreksi tanggal masuk, dan hapus penghuni baru diuji lewat tes, belum dicoba di emulator.
- Temuan Rendah di `AUDIT.md`. Belum ada commit/push.

## Perbaikan temuan Rendah audit — 16 Desember 2026

Status tiap temuan ada di `AUDIT.md`. Skema tetap DB v5. Perubahan aturan:

- Reservasi yang seluruh periodenya lewat tidak lagi menahan kamar atau mengunci akun. Pengajuan yang tanggal mulainya lewat tidak bisa diterima.
- Mengubah ulasan tidak mengganti tanggal pembuatannya.
- Nomor kamar unik tanpa beda kapital juga untuk huruf beraksen. Jumlah barang maksimal 100.000 dijaga di DAO.
- Membaca daftar tagihan hanya menulis bulan yang belum ada, tidak lagi menulis ulang semua tagihan.
- Foto kos baru disimpan sebagai nama berkas. Path absolut lama tetap dibaca.

Struktur kode:

- `detail_kos_page.dart` dipecah menjadi `detail_gallery.dart`, `detail_reviews.dart`, dan `detail_section.dart`.
- `widgets/checkout_impact.dart` dipakai di kedua lembar check-out.
- `TabVisibility` di `widgets/data_loader.dart` menunda muat ulang tab tersembunyi.
- `models/favorit.dart` dan `KamarDao.emptyRooms` dihapus karena tidak dipakai.

**Validasi:** `flutter analyze` bersih, 167 tes lulus, build debug berhasil. Dicek di emulator API 35: Cari, Detail Kos, Belum Bayar, catat cicilan, terima pengajuan, Daftar Kos, rincian kamar, lembar Penghuni Keluar, form penghuni, Kelola User, dan Kelola Kos.

Tersisa:

- 14.3: keystore rilis kelompok belum ada.
- 1.6, 2.4, 2.6 (indeks ganda), 3.4, 7.7, dan 8.9 sengaja dibiarkan; alasannya di `AUDIT.md`.
- Belum dicek di HP fisik atau dengan TalkBack. Belum ada commit/push.

## Font lokal dan ikon merek — 19 Desember 2026

- **Font (14.7):** DM Sans 400/500/600/700 dipaketkan di `assets/fonts/` beserta lisensi OFL. `google_fonts` tidak lagi mengunduh saat aplikasi berjalan.
- **Ikon bintang delapan arah (`spark`) dihapus** atas permintaan pengguna karena mirip logo Claude: di kop bottom sheet, Login/Registrasi, Splash, dan kaki Beranda. Menu "Tentang Koswata" memakai ikon rumah. Jangan dipakai lagi; `index.html` sebagai prototipe tidak diubah.
- **Validasi:** `flutter analyze` bersih, 168 tes lulus, build debug berhasil. Dicek di emulator API 35 dalam mode pesawat tanpa cache font. Belum dicek di HP fisik. Belum ada commit/push.

## Ikon aplikasi — 19 Desember 2026

- Ikon bawaan Flutter diganti logo rumah Koswata (rumah putih, lingkaran hitam) atas persetujuan pengguna. Garisnya sama dengan `_HousePainter` di `splash_page.dart`.
- Berkas di `android/app/src/main/res/`: `drawable/ic_launcher_foreground.xml`, `values/colors.xml`, `mipmap-anydpi-v26/ic_launcher.xml` (Android 8+), dan PNG `mipmap-*` (Android 7).
- `values-v31` dan `values-night-v31` mengatur layar pembuka Android 12+. Tanpa itu sistem menggambar rumah putih di latar putih sehingga tidak terlihat.
- **Validasi:** `flutter analyze` bersih, 168 tes lulus, build debug berhasil. Ikon dan layar pembuka dicek di emulator API 35, mode terang dan gelap. Belum dicek di Android 7 atau HP fisik. Belum ada commit/push.
