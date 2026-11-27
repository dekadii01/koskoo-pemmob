# Panduan Claude Code — Koswata

## Tujuan pekerjaan

Nama produk: **Koswata** (sebelumnya Temu Kos). Identitas teknis tetap memakai nama lama agar instalasi/data tidak terputus: paket Dart `temu_kos`, `applicationId` `com.temukos.temu_kos`, file DB `temu_kos.db`, email demo `@temukos.id`. Prototipe `index.html` masih menampilkan nama Temu Kos dan tidak diubah.

Konversi prototipe HTML yang sudah disetujui menjadi aplikasi **Flutter native Android** dan implementasikan seluruh fungsi pada PRD dengan database SQLite lokal. Pertahankan desain, aset kos, hierarki konten, dan interaksi yang sudah disetujui. Login, Registrasi, dan Splash Screen dikerjakan sebagai satu alur auth.

Dokumen ini adalah instruksi pelaksanaan, bukan klaim bahwa proyek Flutter atau fiturnya sudah selesai.

## Baca sebelum bekerja

1. [handoff.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/handoff.md>): kondisi awal, gap, urutan implementasi.
2. [prd.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/prd.md>): cakupan fungsi, aturan bisnis, skema, kriteria penerimaan.
3. [design.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/design.md>): design system dan keputusan visual terbaru.
4. [index.html](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/index.html>): source acuan tampilan, konten, dan interaksi tiap halaman; baca juga template JavaScript yang membentuk komponen dinamis.
5. [assets/sources.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/assets/sources.md>): aset aktif dan sumber foto.

Tautan di atas menunjuk workspace saat serah terima. Jika folder dipindah, temukan berkas dengan nama yang sama pada root repo.

### Pembagian acuan

- Instruksi terbaru pengguna menentukan scope dan preferensi kerja.
- PRD menentukan perilaku target, role, data, validasi, dan aturan bisnis.
- HTML menjadi acuan visual konkret; design.md menjelaskan pola dan tokennya.
- handoff.md menerangkan kondisi awal dan pekerjaan tersisa.
- Fungsi yang belum ada di HTML tetap harus diimplementasikan jika diwajibkan PRD.
- Kekurangan implementasi demo tidak dijadikan fitur target. Jika PRD dan source tidak sejalan, ikuti keputusan final yang didokumentasikan; jangan menebak perubahan visual besar.

## Cara bekerja

- Inventarisasi proyek yang benar-benar tersedia. Jangan menganggap Flutter sudah diinisialisasi.
- Default lokasi proyek Flutter baru: `flutter_app/`, sehingga source HTML dan dokumen di root tetap utuh. Struktur `lib/` pada PRD berlaku di dalam proyek tersebut. Ikuti lokasi lain jika pengguna menentukannya.
- Saat konversi penuh diminta, kerjakan modul berurutan dan tuntaskan scope; jangan berhenti pada rencana, widget statis, tombol toast, atau demonstrasi data di memori.
- Jika pengguna meminta satu modul/halaman per giliran, ikuti batas tersebut. Laporkan kemajuan per modul dengan singkat.
- Tidak melakukan redesign halaman yang sudah disetujui. UI baru yang dibutuhkan untuk memenuhi fungsi PRD memakai pola komponen yang sama.
- Pertahankan file sumber dan perubahan pengguna. Jangan menimpa index.html untuk menyederhanakan konversi. Jangan reset database pengguna, menghapus repo, atau membuat commit/push otomatis.
- Catat perubahan penting dan progres pada handoff.md; tulis README di proyek Flutter dengan cara menjalankan, versi SDK aktual, akun demo, dan keterbatasan.

## Preferensi pengecekan pengguna

Pengguna meminta **tidak melakukan pengecekan otomatis** dan ingin mereview sendiri. Preferensi ini berlaku sampai ada instruksi baru.

- Jangan otomatis menjalankan `flutter analyze`, `flutter test`, `flutter build`, `flutter run`, browser test, screenshot QA, atau emulator sebagai pengecekan.
- Pembacaan source dan perubahan yang diperlukan untuk implementasi tetap dilakukan. Inisialisasi proyek dan pemasangan dependensi yang diperlukan adalah pekerjaan setup, bukan bukti lulus pengujian.
- Boleh menyiapkan pengujian yang relevan untuk aturan data berisiko; jangan menjalankannya tanpa permintaan yang memperbarui preferensi tersebut.
- Sampaikan apa yang diimplementasikan, cara pengguna meninjau, dan bagian yang belum diuji. Jangan menyatakan semua tes lulus atau aplikasi berjalan tanpa bukti.
- Kriteria penerimaan PRD tetap berlaku. Jika pengguna kemudian meminta pengujian, jalankan pemeriksaan yang relevan dan laporkan hasil sebenarnya.

## Implementasi target

- Widget Flutter native; jangan memakai WebView sebagai aplikasi utama.
- SQLite melalui sqflite sebagai sumber data utama. Preferences hanya untuk identitas sesi/preferensi kecil; bukan penyimpan database bisnis.
- Pisahkan Page, widget bersama, model, repository/DAO, session, validator, dan formatter. Pilih state management yang sederhana dan konsisten dengan ukuran proyek.
- Tentukan versi SDK/dependensi dari lingkungan yang tersedia dan kompatibilitasnya, lalu catat versi aktual. Angka versi lama di riwayat dokumen bukan bukti instalasi.
- Semua daftar, detail, dashboard, pencarian, dan admin membaca data relasional yang sama. Sesudah mutasi, refresh state yang relevan.
- Gunakan `Form`/`TextFormField`/validator dan feedback inline. Tangani loading, data kosong, error, aksi disabled, dan konfirmasi yang diperlukan.
- Aplikasi tidak memakai backend, cloud auth, sinkronisasi, chat internal, booking online, atau payment gateway.

## Aturan data yang wajib dijaga

- Pisahkan role, status aktif akun, dan status verifikasi pemilik.
- Periksa role/kepemilikan di repository/DAO dan guard halaman, termasuk akses langsung melalui ID. Menyembunyikan tombol saja tidak cukup.
- Pemilik hanya mengelola kos/kamar/penghuni/pembayaran miliknya. Penghuni hanya mengakses barang pada relasi aktifnya sendiri.
- Status kamar dihitung dari penghuni aktif. Jangan simpan status Kosong/Terisi sebagai sumber kebenaran kedua.
- Maksimal satu penghuni aktif per kamar dan satu relasi aktif per akun pencari. Gunakan transaksi dan constraint/index DB sesuai PRD.
- Maksimal satu pembayaran per penghuni/periode dan satu ulasan per akun/kos. Tangani pelanggaran UNIQUE secara ramah.
- Semua tanggal, nominal, kategori, kondisi, email, nomor HP, dan koordinat divalidasi. Stable ID tidak berubah ketika nomor kamar diedit.
- Penghuni Keluar mengisi tanggal keluar; tidak menghapus riwayat. Penautan akun opsional dan tidak mengubah role pencari menjadi role baru.
- Hapus data master yang masih terpakai harus ditolak dengan alasan. Akun admin tidak boleh dihapus/dinonaktifkan.
- Penghapusan akun pencari melepaskan hubungan akun dari penghuni; tidak otomatis mengosongkan kamar atau menghapus barang/pembayaran.
- Seed satu kali pada database baru. Jangan menghidupkan kembali data yang dihapus setiap startup.
- Sesi dipulihkan dengan memeriksa user pada DB; akun nonaktif/terhapus tidak boleh tetap memperoleh akses dari preferences lama.

## Keputusan UI yang harus dipertahankan

- Tema monokrom, DM Sans, kartu abu-abu muda, tombol pil hitam/putih, SVG/ikon outline yang konsisten.
- Foto kos kelas menengah, bukan properti mewah; gunakan aset aktif yang sudah disetujui.
- Lima menu per role, pusat ikon berjarak seragam, menu ketiga tepat di tengah. Beranda/Dashboard menggunakan ikon rumah.
- Pencari: Beranda / Cari / Kos Saya / Favorit / Profil. Kos Saya tetap ada walaupun belum terhubung, dengan empty state sesuai kondisi.
- Pemilik: Dashboard / Kamar / Penghuni / Pembayaran / Profil.
- Admin: Dashboard / Verifikasi / User / Kos / Profil.
- Bottom bar pencari tanpa padding horizontal; bar pemilik/admin memakai padding konten 20/24 px. Lihat design.md untuk detail terbaru.
- Stack Beranda berganti saat kartu diketuk; panah membuka detail dan hati menyimpan favorit. Pemilih lokasi Beranda membuka bottom sheet, bukan langsung Cari.
- Detail Kos yang ada dipertahankan; jangan mengembalikan kalkulasi biaya ngekos yang sudah dihapus. CTA Hubungi WhatsApp.
- Bottom sheet beradius besar menggantikan modal generik. Form/detail tertentu memakai footer aksi, bukan bottom navigation.
- Hormati reduced motion dan safe area. Ukuran maksimum shell HTML 430 px adalah referensi komposisi, bukan alasan membuat aplikasi Android menjadi WebView atau menambah status bar iPhone palsu.

## Auth dan Splash

- Splash, Login, Registrasi merupakan bagian yang belum memiliki UI HTML dan dibuat dalam satu alur yang konsisten.
- Splash menginisialisasi DB/seed dan memeriksa sesi; tampilkan error/retry jika gagal. Animasi pembuka logo Koswata (±1,6 detik) disetujui pengguna; jalankan paralel dengan inisialisasi dan lewati saat reduced motion.
- Registrasi hanya pencari/pemilik; Super Admin dari seed. Terapkan hash + salt sesuai PRD dan UNIQUE email ternormalisasi.
- Login menampilkan/sembunyikan password, validasi, feedback error, link registrasi, dan Jelajahi kos dulu.
- Route setelah login mengikuti role. Status pemilik pending/rejected ditampilkan terpisah dari status aktif akun.
- Tombol akses demo lintas role di Profil HTML bukan mekanisme otorisasi target Flutter; gantikan dengan sesi akun yang sesuai.

## Laporan akhir modul

Cantumkan: file/modul yang berubah, perilaku yang sudah diterapkan, langkah review manual singkat, serta keterbatasan atau pengujian yang belum dijalankan. Bedakan “diimplementasikan” dan “terverifikasi”.
