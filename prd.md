# PRD: Aplikasi Manajemen & Pencarian Kos Bali

| | |
|---|---|
| **Nama aplikasi** | Koswata (sebelumnya Temu Kos; diganti 27 November 2026) |
| **Jenis** | Proyek UAS, aplikasi mobile |
| **Platform** | Android (dijalankan langsung di HP) |
| **Stack** | Flutter stable, Dart, sqflite; gunakan SDK yang tersedia dan catat versi aktual di README |
| **Tim** | 1 orang (dibantu Claude) |
| **Durasi** | 14 hari |
| **Versi dokumen** | 1.2 (27 November 2026; diselaraskan dengan UI yang disetujui) |

---

## 1. Ringkasan

Koswata adalah aplikasi mobile yang menggabungkan dua hal dalam satu database lokal:

1. **Sistem pencatatan kos** untuk pemilik: kamar, penghuni, dan pembayaran sewa bulanan.
2. **Platform pencarian kos khusus wilayah Bali** untuk pencari kos, yang membaca ketersediaan kamar langsung dari data pencatatan tersebut, sehingga pemilik tidak perlu input dua kali.

Aplikasi memiliki tiga role (Pemilik, Pencari/Penghuni, Super Admin) dan berjalan sepenuhnya secara lokal di satu perangkat. Tidak ada server, sinkronisasi antar-perangkat, maupun pembayaran online.

### 1.1 Acuan implementasi dan status proyek

- Nama produk: **Koswata**. Identitas teknis tetap memakai nama lama agar instalasi/data tidak terputus: paket Dart `temu_kos`, `applicationId` `com.temukos.temu_kos`, file DB `temu_kos.db`, email demo `@temukos.id`. Prototipe `index.html` masih menampilkan nama Temu Kos dan tidak diubah.

- `index.html` adalah prototipe visual/interaksi yang telah diiterasi dan disetujui pengguna. Implementasi target adalah **Flutter native**, bukan WebView atau pembungkus HTML.
- `design.md` mendokumentasikan sistem visual terbaru. PRD mengatur fungsi/aturan bisnis; HTML dan design.md mengatur tampilan. Fungsi demo yang belum lengkap tidak membatalkan kebutuhan PRD.
- Halaman pencari/penghuni, pemilik, dan admin sudah memiliki representasi UI HTML. Login, Registrasi, dan Splash Screen belum dibuat; pengguna ingin ketiganya dikerjakan sebagai satu alur auth.
- JavaScript, array contoh, hash routing, dan localStorage bukan implementasi database/autentikasi Flutter. Seluruh fungsi harus diwujudkan di Dart dan database lokal.
- Panduan pelaksanaan ada pada `CLAUDE.md`; kondisi awal dan pekerjaan tersisa ada pada `handoff.md`.
- Target 14 hari pada dokumen awal adalah rencana awal, bukan bukti progres atau tenggat baru. Prioritas menentukan urutan pekerjaan, bukan izin menghilangkan fitur yang diminta.

## 2. Latar Belakang dan Tujuan

**Latar belakang.** Tugas UAS meminta aplikasi pencatatan kamar, penghuni, dan pembayaran sewa untuk pemilik kos, dengan izin dosen untuk mengembangkan fitur dan scope. Pengembangan dipilih ke arah platform pencarian kos Bali karena data kamar kosong yang sudah tercatat otomatis bernilai sebagai informasi ketersediaan.

**Tujuan.**
1. Memenuhi 100% syarat minimal tugas dari dosen (lihat bagian 12).
2. Menambah nilai lewat platform pencarian kos, manajemen multi-role, dan pencatatan barang penghuni.
3. Menghasilkan aplikasi yang stabil dan siap didemokan di HP, dengan data contoh yang realistis.

**Bukan tujuan (non-goals).**
- Sinkronisasi data antar-perangkat atau backend online.
- Pembayaran online (payment gateway). Booking online antar-perangkat juga di luar scope; yang ada hanya **pengajuan sewa lokal** tanpa pembayaran (bagian 5.6).
- Chat di dalam aplikasi (kontak lewat WhatsApp).
- Publikasi ke Play Store.

## 3. Pengguna dan Role

| Role | Deskripsi | Kebutuhan utama |
|---|---|---|
| **Pemilik kos** | Mengelola satu atau lebih kos | Mencatat kamar, penghuni, pembayaran; tahu siapa yang belum bayar; kosnya tampil di pencarian |
| **Pencari kos** | Pengguna umum yang mencari kos di Bali | Menemukan kamar kosong sesuai lokasi, harga, tipe, fasilitas; menghubungi pemilik; menyimpan favorit |
| **Penghuni** | Pencari yang akunnya dihubungkan pemilik ke data penghuni aktif | Mencatat barang pribadi di kos |
| **Super Admin** | Developer/pengelola platform | Memverifikasi pemilik, mengelola user dan kos |

Catatan: Penghuni bukan role terpisah di database. Ia adalah akun ber-role `pencari` yang terhubung ke baris di tabel `penghuni` (lewat `penghuni.user_id`), sehingga memperoleh akses ke data pribadi pada tab "Kos Saya". Tab tersebut tetap terlihat dalam navigasi lima menu; akun yang belum terhubung mendapat empty state yang menjelaskan cara menghubungkannya.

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

**Cakupan konversi:** seluruh fitur dalam PRD tetap ditargetkan. P0–P3 menentukan urutan implementasi; pengurangan scope memerlukan keputusan pengguna, tidak dilakukan diam-diam. Ulasan/rating, foto kos, dan peta tidak punya tahap sendiri: ketiganya dikerjakan menyatu dengan modul kos (P1) dan detail kos (P2).

## 5. Kebutuhan Fungsional

### 5.1 Autentikasi dan Akun (P0)

| ID | Kebutuhan |
|---|---|
| AUTH-1 | Pengguna dapat mendaftar sebagai **pencari** atau **pemilik** (nama, email, password). |
| AUTH-2 | Email harus unik dan berformat valid; password minimal 6 karakter. |
| AUTH-3 | Password disimpan dalam bentuk hash (SHA-256 + salt), tidak pernah plain text. |
| AUTH-4 | Akun pemilik baru berstatus `pending` sampai disetujui Super Admin. Pemilik `pending` dapat login tetapi kosnya tidak tampil di Cari Kos. |
| AUTH-5 | Simpan identitas sesi melalui `shared_preferences`. Saat startup/resume sesi, baca ulang user, role, dan status dari SQLite; sesi user terhapus/nonaktif tidak boleh memberi akses. Jangan simpan password di preferences. |
| AUTH-6 | Logout menghapus sesi dan kembali ke halaman login. |
| AUTH-7 | Akun Super Admin dibuat otomatis (seed) saat database pertama kali dibuat. |
| AUTH-8 | Navigasi dan akses halaman/data ditentukan role di lapisan halaman dan layanan/DAO. Deep link atau tombol kembali tidak boleh melewati pembatasan. |
| AUTH-9 | Splash Screen menginisialisasi database/seed dan memeriksa sesi sebelum menuju Login atau shell sesuai role. Animasi pembuka logo Koswata (±1,6 detik, keputusan pengguna 27 Nov 2026) berjalan paralel dengan inisialisasi dan dilewati bila reduced motion aktif. Error inisialisasi memberi pesan dan aksi coba lagi. |
| AUTH-10 | Login menyediakan Jelajahi kos dulu. Tamu dapat membuka Beranda, Cari, dan Detail Kos; aksi favorit/ulasan serta data penghuni meminta login. Setelah login, navigasi mengikuti role. |
| AUTH-11 | Status aktif akun terpisah dari verifikasi pemilik. Akun nonaktif tidak dapat login; pemilik pending/rejected yang aktif tetap dapat masuk ke area pemilik dengan informasi status, tetapi kosnya tidak tampil di pencarian. Catatan penolakan ditampilkan bila tersedia. |

### 5.2 Modul Pemilik (P1)

**Kos**

| ID | Kebutuhan |
|---|---|
| KOS-1 | CRUD kos: nama, alamat, kota/kabupaten (pilihan wilayah Bali), jenis (putra/putri/campur), nomor WhatsApp, foto utama, dan titik lokasi (latitude/longitude). |
| KOS-2 | Pemilik hanya melihat dan mengubah kos miliknya. |
| KOS-3 | Kos yang masih memiliki kamar tidak dapat dihapus; tampilkan pesan alasan. |
| KOS-4 | Foto utama kos dipilih dari galeri atau kamera (`image_picker`), dikompres, disalin ke penyimpanan aplikasi, dan path-nya disimpan di database. Tanpa foto, tampil placeholder. |
| KOS-5 | Titik lokasi dipilih dengan mengetuk peta pada form kos (penanda dapat dipindah). Koordinat divalidasi berada di wilayah Bali (lat -9.0 s/d -8.0, lng 114.4 s/d 115.8). |
| KOS-6 | Nomor WhatsApp wajib valid 10–14 digit setelah normalisasi tanda pemisah; nama/alamat/tipe/wilayah wajib diisi. Tipe kos adalah Putra/Putri/Campur, wilayah berasal dari sembilan kabupaten/kota Bali. |

**Kamar**

| ID | Kebutuhan |
|---|---|
| KMR-1 | CRUD kamar: kos, nomor kamar, tipe, harga per bulan, fasilitas. |
| KMR-2 | Nomor kamar unik dalam satu kos setelah trim dan perbandingan tanpa membedakan kapitalisasi. ID kamar tetap ketika nomor diubah. |
| KMR-3 | Harga Rupiah wajib bilangan bulat lebih dari 0, maksimal Rp 1.000.000.000, mengikuti validasi form yang disetujui. |
| KMR-4 | **Status kamar (Kosong/Terisi) tidak disimpan**, melainkan dihitung: terisi jika ada penghuni dengan `tanggal_keluar IS NULL`. |
| KMR-5 | Daftar kamar dapat dicari (nomor/tipe) dan difilter (status, kos). |
| KMR-6 | Kamar yang pernah memiliki penghuni, sedang direservasi, atau masih punya pengajuan menunggu tidak dapat dihapus; tampilkan pesan alasan. |

**Penghuni**

| ID | Kebutuhan |
|---|---|
| PNG-1 | CRUD penghuni: nama, nomor HP, asal, tanggal masuk, kamar. |
| PNG-2 | Saat tambah hanya kamar kosong dapat dipilih. Saat ubah penghuni aktif, kamar saat ini tetap tersedia bersama kamar kosong pada kos tersebut. Periksa ulang ketersediaan dalam transaksi simpan. |
| PNG-3 | Satu kamar hanya boleh memiliki satu penghuni aktif (divalidasi di aplikasi dan query). |
| PNG-4 | Fitur **Penghuni Keluar**: mengisi `tanggal_keluar` sehingga kamar kembali kosong tanpa menghapus riwayat. |
| PNG-5 | Pemilik dapat menghubungkan penghuni ke akun pencari terdaftar (opsional). Satu akun maksimal terhubung ke satu penghuni aktif. Keluar mengakhiri akses aktif tanpa menghapus barang atau riwayat. Pemilik mencari akun dengan email lengkap lalu memastikan nama dan emailnya; daftar semua akun pencari tidak ditampilkan. Pencari dapat melepas tautan yang dibuat pemilik selama belum mencatat barang; hunian dari pengajuan sewa diakhiri lewat pengajuan keluar. |
| PNG-6 | Penghuni yang memiliki riwayat pembayaran atau barang tidak dapat dihapus; tampilkan pesan alasan. Tagihan yang belum dibayar tidak menahan penghapusan dan ikut terhapus. |
| PNG-7 | Nomor HP harus berisi angka valid (10-14 digit setelah normalisasi). |
| PNG-8 | Nama, asal, dan tanggal masuk wajib. Tanggal masuk tidak boleh di masa depan; tanggal keluar berada antara tanggal masuk dan hari ini. Edit riwayat tidak mengaktifkan kembali kamar. Koreksi tanggal masuk menyesuaikan tagihan, dan ditolak bila periode yang dilepas sudah dibayar atau beririsan dengan penghuni lain di kamar itu. |
| PNG-9 | Pada mode ubah, kos tetap terikat seperti UI. Perubahan kamar dalam kos yang sama harus menjaga riwayat pembayaran; nomor kamar pada catatan pembayaran dipertahankan sebagai snapshot. |

**Pembayaran**

| ID | Kebutuhan |
|---|---|
| BYR-1 | Catat pembayaran sewa per bulan: penghuni, bulan, jumlah, tanggal bayar. |
| BYR-2 | Satu penghuni tidak dapat membayar bulan yang sama dua kali (UNIQUE constraint di database + pesan ramah). |
| BYR-3 | Nominal awal mengikuti harga kamar penghuni, dapat diubah; wajib Rupiah bulat lebih dari 0, maksimal Rp 1.000.000.000. Saat edit, nilai tersimpan tidak ditimpa sampai pengguna mengganti pilihan penghuni. |
| BYR-4 | Halaman **Belum Bayar**: daftar penghuni aktif yang belum membayar bulan berjalan. |
| BYR-5 | Daftar pembayaran dapat difilter per bulan dan dicari berdasarkan nama penghuni. |
| BYR-6 | Pembayaran dapat diubah dan dihapus; hapus memakai konfirmasi. Penghuni yang sudah keluar tetap dapat dipilih untuk koreksi/pencatatan riwayat. |
| BYR-7 | Periode sewa memakai YYYY-MM dan terpisah dari tanggal bayar. Tanggal bayar valid, hari ini atau sebelumnya. Filter daftar meliputi kos, bulan, dan nama penghuni; total mengikuti filter aktif. |
| BYR-8 | Belum Bayar hanya menghitung penghuni aktif tanpa catatan pembayaran bulan berjalan. CTA Catat Pembayaran memprefill kos, penghuni, periode berjalan, dan harga kamar; setelah simpan daftar diperbarui. Ini bukan perhitungan cicilan/sisa tagihan. |

**Dashboard Pemilik**

| ID | Kebutuhan |
|---|---|
| DSB-1 | Menampilkan jumlah kamar kosong, jumlah kamar terisi, dan total pembayaran bulan ini. |
| DSB-2 | Menampilkan jumlah penghuni yang belum membayar bulan ini (tautan ke halaman Belum Bayar). |
| DSB-3 | Seluruh angka dihitung hanya dari data milik pemilik yang login. |

### 5.3 Modul Pencari Kos (P2)

| ID | Kebutuhan |
|---|---|
| CRI-1 | Cari Kos dan rekomendasi publik menampilkan kos pemilik aktif dan terverifikasi yang memiliki minimal satu kamar kosong. |
| CRI-2 | Pencarian berdasarkan nama atau alamat kos. |
| CRI-3 | Filter: kota/kabupaten, jenis kos, rentang harga, fasilitas. |
| CRI-4 | **Detail kos**: foto, info kos, peta lokasi, rata-rata rating, daftar kamar kosong beserta harga dan fasilitas, serta daftar ulasan. |
| CRI-5 | Tombol **Hubungi via WhatsApp** membuka WhatsApp dengan pesan awal otomatis. |
| CRI-6 | Pencari dapat menambah/menghapus kos dari **Favorit**; halaman Favorit menampilkan daftarnya. |
| CRI-7 | Pesan jelas jika hasil pencarian atau favorit kosong. |
| CRI-8 | Peta di detail kos menampilkan penanda lokasi (OpenStreetMap lewat `flutter_map`, tanpa API key); tombol "Buka di Google Maps" untuk navigasi. |
| CRI-9 | Kartu kos di Cari Kos menampilkan foto dan rata-rata rating; hasil dapat diurutkan berdasarkan rating atau harga termurah. |
| CRI-10 | Beranda mempertahankan stack kartu bergambar: ketuk kartu mengganti kos, panah membuka detail, hati mengubah favorit. Pemilih Mau ngekos di mana? membuka sheet lokasi; menu Cari membuka halaman pencarian terpisah. |
| CRI-11 | Detail Kos mempertahankan isi/desain yang sudah disetujui. Jangan mengembalikan section Hitung biaya ngekosmu yang dihapus. CTA utama Hubungi WhatsApp; setiap kamar kosong juga punya aksi **Ajukan sewa** (bagian 5.6). Tidak ada pembayaran online. |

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
| BRG-7 | Tab Kos Saya selalu ada pada shell pencari. Penghuni aktif melihat kos/kamarnya; pencari yang belum terhubung atau tamu mendapat empty state dan CTA sesuai konteks. Data barang hanya tersedia bagi penghuni terkait. |

### 5.5 Modul Super Admin (P3)

| ID | Kebutuhan |
|---|---|
| ADM-1 | Dashboard: jumlah user per role, jumlah kos, jumlah pemilik menunggu verifikasi. |
| ADM-2 | Verifikasi pemilik: cari nama/email, filter Menunggu/Disetujui/Ditolak, lihat detail, setujui/tolak akun pending dengan konfirmasi. Simpan tanggal keputusan dan catatan penolakan opsional. Pemilik yang ditolak dapat dikembalikan ke Menunggu lewat Tinjau ulang. |
| ADM-3 | Kelola User: cari nama/email, filter role/status, lihat detail, aktifkan/nonaktifkan, hapus dengan konfirmasi dan guard relasi. Mengubah status aktif tidak mengubah keputusan verifikasi. |
| ADM-4 | Kelola Kos: seluruh kos/pemilik/wilayah, filter wilayah, detail, status tampil, dan hapus dengan konfirmasi/guard relasi. |
| ADM-5 | User yang masih memiliki kos tidak dapat dihapus; kos yang masih memiliki kamar tidak dapat dihapus, dengan pesan alasan. Akun pencari dengan reservasi aktif juga tidak dapat dihapus. |
| ADM-6 | Akun Super Admin tidak dapat dihapus atau dinonaktifkan. |
| ADM-7 | Admin dapat melihat dan menghapus ulasan yang tidak pantas dari halaman Kelola Kos. |

### 5.6 Pengajuan Sewa Lokal (keputusan pengguna, 3 Desember 2026)

Booking dibuat di dalam aplikasi agar pemilik tidak perlu menambah penghuni manual untuk calon penghuni yang memakai Koswata. Karena data hanya tersimpan di SQLite satu perangkat, pengajuan dan keputusannya terjadi di perangkat yang sama (pencari dan pemilik login bergantian, sesuai skenario demo). Tidak ada server, notifikasi antar-HP, atau pembayaran.

| ID | Kebutuhan |
|---|---|
| PNJ-1 | Akun pencari dapat mengajukan sewa satu kamar kosong dari Detail Kos: nama, nomor HP (10–14 digit), asal, rencana tanggal masuk (hari ini s.d. 90 hari), catatan opsional (maks. 300 karakter). Tamu diminta login. |
| PNJ-2 | Pengajuan ditolak bila akun sudah menjadi penghuni aktif, masih punya pengajuan `menunggu` (partial UNIQUE index), kamar terisi, atau pemilik kos tidak aktif/terverifikasi. |
| PNJ-3 | Pencari melihat status pengajuan (Menunggu/Diterima/Ditolak/Dibatalkan, beserta alasan penolakan) di Kos Saya dan dapat membatalkan pengajuan yang masih menunggu. |
| PNJ-4 | Pemilik melihat pengajuan untuk kamar di kos miliknya (scope `kos.owner_id`) dari Dashboard dan Daftar Penghuni, lalu **Terima** atau **Tolak** (alasan opsional). |
| PNJ-5 | Terima berjalan dalam satu transaksi: penghuni aktif dibuat dari data pengajuan dengan tanggal masuk ≤ hari ini, akun pencari tertaut, kamar menjadi terisi, dan pengajuan lain yang menunggu untuk kamar itu ditolak otomatis. Aturan PNG-2/3/5 tetap berlaku. |
| PNJ-6 | Pembayaran tetap disepakati di luar aplikasi dan dicatat pemilik di menu Pembayaran. WhatsApp tetap tersedia untuk bertanya. |

## 6. Aturan Bisnis (Ringkasan)

1. Status kamar selalu **dihitung** dari data penghuni aktif, tidak disimpan.
2. Satu kamar = maksimal satu penghuni aktif.
3. Hanya kamar kosong yang dapat dipilih saat menambah penghuni.
4. Satu penghuni = maksimal satu pembayaran per bulan.
5. Data master yang dipakai oleh data lain **tidak boleh dihapus**; aplikasi menampilkan alasannya:
   - kos berisi kamar, kamar pernah dihuni, penghuni punya pembayaran atau barang, user punya kos.
6. Pemilik hanya mengakses data kosnya; penghuni hanya mengakses barangnya.
7. Kos tampil di pencarian publik hanya jika pemilik aktif, terverifikasi, dan ada kamar kosong.
8. Validasi dilakukan di form **dan** di lapisan database/layanan dalam transaksi sebagai pengaman kedua.
9. Status akun aktif/nonaktif dan verifikasi pemilik pending/approved/rejected adalah dua field berbeda.
10. Bulan berjalan mengikuti Asia/Makassar. Data pembayaran/barang disimpan sebagai data lokal; halaman peta dan aplikasi eksternal tetap memerlukan koneksi saat dipakai.
11. Semua aksi pemilik di-scope lewat kos.owner_id, termasuk lookup berdasarkan ID, edit, hapus, penghuni, dan pembayaran. Semua akses barang di-scope lewat penghuni.user_id dan relasi aktif.
12. Tidak ada penghapusan riwayat penghuni ketika keluar atau ketika akun pencarinya dihapus. Penghapusan akun pencari melepaskan relasi penghuni.user_id; kamar tetap ditempati sampai pemilik menandai penghuni keluar.
13. Rating dan jumlah ulasan diperbarui setelah tulis/edit/hapus/moderasi, serta sesudah aplikasi dibuka ulang.

## 7. Model Data

```
users(id PK, nama, email UNIQUE, password_hash, salt, role,
      status_aktif, status_verifikasi NULL, catatan_penolakan NULL,
      diverifikasi_pada NULL, dibuat_pada)
kos(id PK, owner_id FK->users, nama, alamat, kota, jenis, no_wa, foto_path NULL,
    latitude, longitude)
kamar(id PK, kos_id FK->kos, nomor, tipe, harga, fasilitas, UNIQUE(kos_id, nomor))
penghuni(id PK, kamar_id FK->kamar, user_id FK->users NULL, nama, no_hp, asal,
         tanggal_masuk, tanggal_keluar NULL)
pembayaran(id PK, penghuni_id FK->penghuni, bulan 'YYYY-MM', jumlah, tanggal_bayar,
           nomor_kamar_snapshot,
           UNIQUE(penghuni_id, bulan))
barang(id PK, penghuni_id FK->penghuni, nama, kategori, jumlah, kondisi, tanggal_beli)
favorit(id PK, user_id FK->users, kos_id FK->kos, UNIQUE(user_id, kos_id))
ulasan(id PK, user_id FK->users, kos_id FK->kos, rating, komentar, dibuat_pada,
       UNIQUE(user_id, kos_id))
pengajuan(id PK, user_id FK->users, kamar_id FK->kamar, nama, no_hp, asal,
          rencana_masuk, catatan NULL, status, alasan_tolak NULL,
          penghuni_id FK->penghuni NULL, dibuat_pada, diputuskan_pada NULL)   -- DB versi 2
```

Tabel `pengajuan` ditambahkan lewat migrasi `onUpgrade` versi 2 (database lama tidak dihapus). `status`: menunggu/diterima/ditolak/dibatalkan; partial UNIQUE index pada `user_id` ketika `status = 'menunggu'`.

Relasi utama: `users 1-N kos 1-N kamar 1-N penghuni 1-N pembayaran`, `penghuni 1-N barang`, dan `users N-N kos` lewat `favorit` dan `ulasan`.

Ketentuan skema dan transaksi:

- `role`: pencari/pemilik/admin; `status_aktif`: aktif/nonaktif; `status_verifikasi`: pending/approved/rejected untuk pemilik, NULL untuk role lain. Jangan gabungkan ketiganya menjadi satu enum.
- Normalisasi email (trim/lowercase) sebelum UNIQUE. Nomor kamar dinormalisasi untuk UNIQUE per kos. Harga/jumlah pembayaran memakai integer Rupiah; kategori, kondisi, rating, dan nilai positif memakai CHECK/validasi DAO.
- Aktifkan `PRAGMA foreign_keys = ON`. Tambahkan partial UNIQUE index pada penghuni(kamar_id) ketika tanggal_keluar IS NULL, serta pada penghuni(user_id) ketika user_id IS NOT NULL dan tanggal_keluar IS NULL.
- Gunakan transaksi untuk tambah/pindah/keluar penghuni, penautan akun, dan hapus data berelasi. Tangani kegagalan constraint sebagai pesan Indonesia yang jelas.
- Penghapusan kos diblokir bila ada kamar; kamar diblokir bila pernah dihuni; penghuni diblokir bila memiliki pembayaran/barang; user diblokir bila memiliki kos. Guard ada pada lapisan data, bukan hanya disabled button.
- Saat akun pencari dihapus, set penghuni.user_id menjadi NULL dan pertahankan penghuni/pembayaran/barang. Hapus favorit/ulasan akun tersebut dalam transaksi agar tidak menyisakan FK yatim; perbarui rating. Akun admin tidak dapat dihapus/dinonaktifkan.
- Kos tanpa kamar dapat dihapus bersama favorit/ulasannya secara transaksional. Bersihkan hanya file foto milik aplikasi yang tidak dipakai lagi.
- Seed dijalankan sekali pada database baru. Restart tidak boleh menambah ulang data yang dihapus atau menduplikasi akun/transaksi.
- `nomor_kamar_snapshot` menjaga label kamar pada riwayat pembayaran ketika nomor/penempatan kamar kemudian berubah. ID kamar dan penghuni tetap stabil.
- Jika target DB berkembang, gunakan migrasi onUpgrade. Jangan menghapus database pengguna untuk menyelesaikan migrasi.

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
| 24 | Beranda | Pencari, tamu |
| 25 | Splash Screen | Semua |

### Navigasi per role — keputusan UI terbaru

- **Pencari/penghuni:** Beranda · Cari · Kos Saya · Favorit · Profil.
- **Pemilik:** Dashboard · Kamar · Penghuni · Pembayaran · Profil. Daftar Kos dan Belum Bayar diakses dari dashboard/halaman terkait.
- **Super Admin:** Dashboard · Verifikasi · User · Kos · Profil.

Semua role menggunakan lima posisi sama lebar; menu ketiga berada di tengah. Ikon Beranda/Dashboard berupa rumah. Ikuti `design.md` dan HTML untuk ukuran/padding: main-navigation pencari saat ini tanpa padding horizontal; bar pemilik/admin tetap 20/24 px. Detail dan form dapat mengganti menu bawah dengan footer aksi.

Kos Saya tetap terlihat saat belum terhubung, tetapi tidak membuka data penghuni tanpa relasi aktif. Tamu yang menekan Favorit/Kos Saya/Profil menerima state/CTA masuk yang sesuai; semua mutasi akun dilindungi. Tombol demo berpindah role pada HTML diganti sesi login dan shell sesuai role pada Flutter.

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
│   ├── auth/        splash_page.dart, login_page.dart, register_page.dart
│   ├── pemilik/     dashboard, kos, kamar, penghuni, pembayaran, belum_bayar
│   ├── pencari/     beranda, cari_kos, detail_kos, favorit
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

Kredensial demo dicantumkan di README, password di database tetap berupa hash + salt. Seed minimal memenuhi cakupan di atas; boleh mempertahankan/memperluas data HTML yang sudah ada agar tampilan familiar. Seed HTML saat ini berbeda jumlahnya dari target: jangan mengklaim seluruh target seed Flutter sudah terpenuhi. Gunakan foto kos yang sudah disetujui dan dokumentasikan aset tambahannya. Foto seed yang dipaketkan tetap terlihat offline; tile peta tetap membutuhkan internet.

## 12. Pemetaan Syarat Dosen

| Syarat dosen | Pemenuhan |
|---|---|
| Flutter + Dart, jalan di emulator/HP | Dijalankan langsung di HP fisik |
| Minimal 6 halaman, bottom navigation | Halaman pada bagian 8; lima menu per role sesuai UI terbaru |
| Halaman Dashboard | Dashboard Pemilik dan Dashboard Admin |
| sqflite, minimal 3 tabel, minimal 1 FK | 9 tabel (8 + pengajuan), banyak FK |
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

1. Seluruh kebutuhan fungsional P0–P3 pada PRD diimplementasikan pada Flutter native dan diverifikasi; bukan hanya tampilan atau tombol demo.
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
4. README berisi versi SDK/dependensi aktual, cara menjalankan di Android, akun demo, fitur yang sudah diimplementasikan, dan keterbatasan. Riwayat Git mengikuti strategi bagian 14 bila pengguna mengizinkan commit.
5. Splash/Login/Registrasi membentuk satu alur; sesi bertahan setelah restart; logout, user nonaktif/terhapus, dan akses role yang tidak sesuai ditangani tanpa membocorkan data.
6. Lima menu, stack Beranda, footer aksi, foto kos, dan style monokrom mengikuti HTML/design.md. Halaman auth baru mengikuti sistem yang sama; tidak melakukan redesign halaman yang sudah disetujui.
7. CRUD, favorit, ulasan/moderasi, penautan penghuni, tanggal keluar, keputusan admin, dan perubahan status tetap konsisten sesudah aplikasi ditutup/dibuka ulang. Tidak ada state utama yang hanya tersimpan di memori.
8. Mengubah/menghapus pembayaran memperbarui dashboard dan Belum Bayar; menghapus ulasan memperbarui rating; mengubah verifikasi/status pemilik memperbarui pencarian.

**Kebijakan pengecekan:** pengguna meminta agar pengecekan tidak dijalankan otomatis. Jangan menjalankan analyze/test/build/run, browser test, atau emulator sebagai pengecekan tanpa instruksi pengguna yang memperbarui preferensi itu. Kriteria di atas tetap target penerimaan, bukan hasil yang boleh diklaim lulus tanpa bukti. Laporkan bagian yang belum diuji dan berikan langkah uji manual; bila pengguna kemudian meminta validasi, lakukan pemeriksaan yang relevan.

## 14. Strategi Git

- Satu repo; branch `main` selalu bisa dijalankan.
- Jika commit diminta/diizinkan pengguna, gunakan satu commit (atau branch kecil) per modul/fitur dengan pesan konvensional:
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

## 17. Serah terima implementasi Flutter

- Baca CLAUDE.md dan handoff.md sebelum mengubah proyek.
- Jangan menganggap tampilan HTML membuktikan autentikasi, SQL constraint, isolasi data, atau persistensi Android sudah berjalan.
- Fungsi hapus kos pemilik, hapus kamar, dan hapus penghuni tetap wajib meskipun prototype belum menyediakan semua tombolnya. Tempatkan aksi pada detail/menu yang konsisten dengan design.md; jangan menambah halaman baru tanpa kebutuhan.
- Menonaktifkan akun harus mencegah login/akses sesuai sesi, bukan hanya mengganti badge admin. Verifikasi pemilik adalah proses berbeda.
- Gunakan widget Flutter, model Dart, repository/DAO, dan SQLite. HTML tidak dimuat sebagai aplikasi utama melalui WebView.
- Tidak ada kebutuhan migrasi otomatis localStorage browser ke Android; gunakan seed baru yang koheren. Jangan menyalin tombstone, user demo hardcode, atau algoritme UI sebagai pengganti desain relasi DB.
- Jangan memotong fitur agar cocok dengan prototype; lengkapi yang belum ada sambil mempertahankan UI yang sudah disetujui.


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

## Revisi tahap kedua — perpanjangan dan pengajuan keluar (3 Desember 2026)

Revisi ini memperbarui batas tahap pertama: perpanjangan dan pengajuan keluar kini termasuk implementasi lokal. Pengujian tetap belum dijalankan.

### Perpanjangan sewa

1. Hanya akun pencari yang tertaut pada hunian aktif dapat mengajukan. Tambahan durasi 1–12 bulan. Tanggal mulai adalah akhir kontrak saat ini, dan tanggal akhir tambahan dihitung dari tanggal mulai tambahan sebagai siklus baru dengan penyesuaian akhir bulan.
2. Form menampilkan periode, harga kamar terbaru dan total tambahan sebelum penghuni mengirim. Harga/periode disalin saat pengajuan; perubahan harga selama form terbuka mewajibkan pengguna memuat ulang penawaran. Pemilik tidak mengubah harga sepihak saat memutuskan.
3. Pengajuan tidak mengubah kontrak atau tagihan. Persetujuan oleh pemilik kos tersebut memperbarui tanggal akhir hunian dan membuat tagihan setiap bulan tambahan dalam satu transaksi. Tagihan lama, pembayaran, dan harga historis tetap. Tarif hunian yang ditampilkan mengikuti periode yang sudah dimulai.
4. Hunian lama/manual tanpa akhir kontrak boleh mengajukan tambahan mulai tanggal 1 bulan berikutnya. Persetujuan menjadikannya kontrak dengan akhir yang jelas, tanpa membuat tunggakan historis baru. Hunian dengan akhir kontrak harus mengajukan dan memperoleh keputusan sebelum tanggal akhir; kontrak lewat waktu diselesaikan langsung dengan pemilik lewat check-out/sewa baru.
5. Pembatalan hanya sebelum keputusan. Perpanjangan disetujui tidak dapat ditarik melalui pembatalan biasa karena telah menjadi kontrak/tagihan. Penolakan memerlukan alasan; tidak mengubah hunian atau tagihan.

### Pengajuan keluar dan check-out

1. Penghuni aktif memilih rencana keluar dari hari ini hingga 365 hari ke depan dan boleh menambahkan catatan. Jika kontrak masih berlaku, rencana tidak boleh melewati akhirnya; perpanjang dahulu jika ingin tinggal lebih lama.
2. Persetujuan pemilik hanya menyetujui rencana; kamar tetap terisi dan akses penghuni tetap aktif. Penghuni masih bisa menarik rencana yang disetujui sebelum check-out.
3. Pemilik mengonfirmasi tanggal keluar aktual yang valid, tidak sebelum check-in dan tidak di masa depan. Tanggal aktual boleh berbeda dari rencana. Proses atomik mengakhiri hunian, membuka kamar, menuntaskan pengajuan keluar, serta menyelaraskan tagihan; akses barang aktif berakhir dan riwayat akun tetap tersedia.
4. Aksi Penghuni Keluar lama memakai proses yang sama, termasuk ketika belum ada pengajuan. Semua perpanjangan yang masih menunggu dibatalkan ketika hunian berakhir. Tagihan mendatang tanpa pembayaran dihapus; tagihan periode terpakai tidak diprorata dan tagihan yang sudah dibayar tetap tersimpan untuk penyelesaian dana langsung.

### Persistensi dan akses

DB **v4** menambahkan tabel `sewa_lanjutan` beserta indeks satu pengajuan terbuka per penghuni. Pengajuan terbuka berarti menunggu keputusan atau pengajuan keluar disetujui yang belum check-out. Satu hunian tidak dapat sekaligus mengajukan perpanjangan dan keluar. Pengajuan disimpan dengan akun pemohon dan snapshot nama; pemilik hanya melihat kos sendiri. Status final tidak dapat diputuskan ulang. Kamar, akun tertaut, dan tanggal masuk tidak boleh diubah saat ada pengajuan terbuka. Hunian dengan riwayat pengajuan tidak dapat dihapus. Migrasi tidak menghapus atau menulis ulang kontrak/tagihan/pembayaran yang sudah ada.

Pencarian berdasarkan tanggal, reservasi kamar berurutan, kedaluwarsa otomatis/no-show, backend, deposit, prorata dan refund otomatis tetap belum termasuk.


## Revisi penutup scope — 3 Desember 2026

Empat pekerjaan disetujui: validasi alur, ketersediaan per periode, rincian biaya, dan pembatalan/tidak datang. Revisi ini memperbarui batas tahap sebelumnya yang masih menunda pencarian periode dan deposit.

1. **Periode:** pencari memilih tanggal masuk (hari ini hingga 90 hari) dan durasi 1–12 bulan; akhir otomatis dan eksklusif. Pencarian/Detail Kos/form pengajuan memakai periode sama. Reservasi berurutan boleh, irisan ditolak. Untuk hunian aktif diperlukan rencana keluar disetujui, bukan sekadar tanggal akhir kontrak. Hasil sesuai jadwal tidak menjamin kamar sudah kosong; check-in menunggu check-out aktual. Perpanjangan memeriksa irisan saat pengajuan dan keputusan. Jadwal keluar yang telah menjadi dasar reservasi berikutnya tidak dapat ditarik sebelum reservasi terkait diselesaikan/dibatalkan.
2. **Biaya:** harga dasar bulanan, deposit sekali 0–Rp 1 miliar, aturan listrik dan air (termasuk/terpisah/konfirmasi). Ditampilkan dan disalin ke pengajuan; harga/biaya berubah ketika form terbuka mewajibkan muat ulang. Utilitas variabel tidak dimasukkan ke total dasar. Tagihan bulanan tetap khusus sewa.
3. **Deposit manual:** kewajiban deposit disalin ke penghuni saat check-in. Pemilik mencatat total diterima, total dikembalikan, dan catatan; pencari hanya membaca miliknya. Terima tidak boleh melebihi kesepakatan, kembali tidak melebihi terima. Riwayat tetap setelah keluar. Tidak ada transfer, potongan otomatis, maupun refund otomatis. Pembayaran sebelum check-in disepakati langsung; catatan aplikasi dimulai setelah hunian dibuat. Perpanjangan tidak menggandakan deposit.
4. **Pembatalan/no-show:** alasan wajib pada UI, tersimpan dengan keputusan. No-show hanya oleh pemilik terkait pada/sesudah tanggal mulai, sebelum check-in; membatalkan komitmen periode tanpa denda/refund otomatis. Pembatalan pencari maupun pemilik melepas reservasi untuk periode lain. Tidak ada kedaluwarsa otomatis.
5. **Persistensi:** DB v5 menambah kolom biaya/deposit/alasan/no-show, mengganti indeks kamar tunggal dengan indeks periode dan trigger penolak irisan. Migrasi mempertahankan akun/hunian/kontrak/tagihan/pembayaran; biaya data lama default deposit 0 dan utilitas konfirmasi.

Hasil validasi 3 Desember: `flutter analyze` bersih, **50 tes lulus** termasuk migrasi dan aturan data baru. Build Android dan review HP dilaporkan di README. Empat pekerjaan ini menutup scope; modul di luar daftar tidak ditambahkan.
