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

### Langkah berikutnya

1. Pengguna menjalankan `flutter analyze` dan memperbaiki/memberi tahu error yang muncul.
2. `flutter test` untuk tes yang sudah disiapkan.
3. Uji manual di HP sesuai bagian 10 dokumen ini; catat hasil sebenarnya di tabel di atas (ubah ke "terverifikasi" hanya dengan bukti).
4. Opsional: paketkan font DM Sans lokal agar tampil offline sejak pembukaan pertama.

## 12. Contoh instruksi awal untuk Claude Code

> Baca CLAUDE.md, handoff.md, prd.md, design.md, dan index.html. Konversikan Temu Kos menjadi Flutter native Android di flutter_app/ dengan seluruh fungsi PRD menggunakan sqflite. Pertahankan UI yang telah disetujui; buat Splash, Login, dan Registrasi sebagai satu alur auth. Kerjakan modul berurutan, implementasikan validasi/constraint/otorisasi dan persistensi, serta lengkapi CRUD yang belum ada di prototype. Jangan menjalankan pengecekan otomatis; saya akan mereview sendiri. Laporkan progres dan hal yang belum diuji dengan jujur.
