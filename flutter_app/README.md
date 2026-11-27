# Koswata — Flutter (Android)

Aplikasi pencarian kos Bali dan pencatatan kos (kamar, penghuni, pembayaran, barang) dengan tiga role — Pencari/Penghuni, Pemilik, Super Admin — memakai **SQLite lokal (sqflite)**. Widget Flutter native; tidak memakai WebView. Acuan UI: `../index.html` dan `../design.md`; acuan fungsi: `../prd.md`.

> Status: seluruh modul PRD **sudah diimplementasikan, tetapi belum diuji**. Sesuai permintaan pengguna, `flutter analyze`, `flutter test`, `flutter build`, `flutter run`, dan emulator **belum dijalankan**. Lihat bagian [Belum diuji](#belum-diuji--risiko-yang-perlu-dicek).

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

Internet diperlukan untuk tile peta OpenStreetMap, font DM Sans (unduhan pertama oleh `google_fonts`; setelah itu tersimpan di cache), dan membuka WhatsApp/Google Maps. Foto seed sudah dipaketkan di `assets/images/`.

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

Data seed: 13 akun, 6 kos (5 kabupaten + 1 kos kosong), 21 kamar, 12 penghuni (10 aktif, 2 sudah keluar), pembayaran 3–6 bulan terakhir dengan 4 penghuni sengaja belum bayar bulan berjalan, 14 barang (semua kategori/kondisi), 12 ulasan. Tanggal seed relatif terhadap hari pertama aplikasi dibuka (zona Asia/Makassar).

## Struktur

```
lib/
├── main.dart                 MaterialApp, lokalisasi id_ID, lifecycle → refresh sesi
├── app/                      theme (token design.md), app_state (sesi, tab, versi data), root_gate (shell per role)
├── models/                   user, kos, kamar, penghuni, pembayaran, barang, favorit, ulasan
├── database/                 db_helper (skema 8 tabel, guard aktor), *_dao, seed_data, app_exception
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
- **Kos Saya & Barang:** selalu tampil; penghuni aktif melihat kos/kamar; CRUD barang dengan ringkasan `N barang (M unit)`, filter kategori (`DropdownButton`) dan kondisi (`ChoiceChip`), akses hanya lewat relasi aktif.
- **Super Admin:** dashboard per role, verifikasi pemilik (setujui/tolak + catatan + tanggal), kelola user (aktif/nonaktif, hapus dengan guard; hapus pencari melepas `penghuni.user_id`, menghapus favorit/ulasan), kelola kos (status tampil, moderasi ulasan, hapus dengan guard kamar).
- **Aturan data di lapisan DAO:** `PRAGMA foreign_keys = ON`, CHECK pada enum/nominal/koordinat/tanggal, partial UNIQUE index penghuni aktif per kamar & per akun, transaksi untuk mutasi berelasi, pemeriksaan role/kepemilikan setiap query (termasuk akses via ID), pesan Indonesia untuk pelanggaran constraint.

## Keterbatasan

- **Foto seed:** `assets/images/kos-teduh.jpg`, `kos-ruang.jpg`, `kos-sela.jpg` (1200 px, diunduh 27 Nov 2026 dari URL di `../assets/sources.md`) dipaketkan sehingga tampil offline. Bila file hilang, aplikasi mundur ke URL ilustrasi lalu placeholder. Foto ilustrasi bukan foto lokasi kos sebenarnya; Kos Lumbung dan Kos Pesisir memakai ulang foto yang sama.
- **Font:** DM Sans dimuat `google_fonts` dan perlu internet pada pembukaan pertama; tanpa koneksi memakai font sistem. Untuk offline penuh, letakkan file TTF DM Sans di folder aset sesuai dokumentasi `google_fonts`.
- **Peta:** pin dipindah dengan mengetuk lokasi baru (belum ada drag pin). Tile memerlukan internet; koordinat tetap bisa diisi manual.
- **Penambahan kecil di luar HTML:** field opsional *Deskripsi singkat* dan *Luas kamar* pada Form Kos (dibutuhkan konten Detail Kos), tautan *Hapus data penghuni*, tombol *Hapus Kos/Kamar* di sheet ringkasan, tautan *Lihat yang belum bayar* di Daftar Pembayaran, dan halaman Splash/Login/Registrasi baru — semuanya memakai pola komponen yang sama.
- Bagian *Di sekitar kos* tidak lagi memakai daftar jarak contoh (tidak ada di skema PRD); diganti catatan untuk menanyakan ke pengelola.
- Hanya satu perangkat; tidak ada backend, sinkronisasi, chat, booking, atau pembayaran online.

## Belum diuji — risiko yang perlu dicek

Belum ada `flutter analyze`/`test`/`build`/`run`. Kode ditulis dan ditinjau manual saja, sehingga masih mungkin ada error kompilasi atau tata letak.

1. Jalankan `flutter analyze` lalu perbaiki error bila ada.
2. Jalankan tes yang disiapkan: `flutter test` (`test/validators_test.dart`, `test/database_rules_test.dart` — memakai `sqflite_common_ffi`).
3. Uji manual di HP sesuai daftar di `../handoff.md` bagian 10 (login/sesi, isolasi pemilik, kamar terisi, pembayaran ganda, guard hapus, penghuni keluar, favorit/ulasan/moderasi, restart aplikasi, foto kos tetap tampil, titik di luar Bali ditolak, perbandingan UI dengan HTML).
