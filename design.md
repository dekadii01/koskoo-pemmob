# Temu Kos — Design Style & Design System

Diperbarui: 27 November 2026 (revisi padding horizontal aplikasi Flutter).

Dokumen ini mendokumentasikan tampilan dan pola interaksi yang diterapkan pada [index.html](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/index.html>). Acuan produk adalah prototipe pencarian dan pengelolaan kos di Bali, dengan konteks pencari/penghuni, pemilik, dan Super Admin.

Dokumen ini menggantikan dokumentasi Articles serta seluruh catatan iterasi sebelumnya. Nama token di bawah merupakan istilah dokumentasi; implementasi saat ini masih memakai utility Tailwind dan nilai literal, bukan variabel tema terpusat.

## 1. Karakter desain

**Tenang, monokrom, ramah, dan berfokus pada tempat tinggal.** Foto kamar menjadi pusat perhatian pada alur pencarian; informasi dan aksi pengelolaan menjadi pusat perhatian pada alur pemilik/admin.

- Gunakan putih dan abu-abu sebagai permukaan, hitam sebagai penekanan serta aksi utama.
- Foto tetap berwarna alami, dengan nuansa putih, abu-abu, dan kayu muda.
- Gunakan sudut membulat besar pada kartu dan bentuk pil pada tombol, badge, serta filter.
- Bentuk hierarki lewat ukuran teks, jarak, dan perbedaan permukaan. Bayangan dipakai terbatas.
- Status dibedakan melalui teks, ikon, garis, dan isi permukaan; tidak bergantung pada warna.
- Bahasa antarmuka Indonesia, dengan nada hangat seperti “Tempat pulang. Awal cerita.” Form dan konfirmasi memakai kalimat langsung.

Hijau dan pink bukan aksen aktif. Tipografi pixel dan komponen statistik membaca dari referensi Articles tidak menjadi bagian sistem Temu Kos.

## 2. Fondasi layout

### App shell dan breakpoint

| Bagian | Implementasi saat ini |
| --- | --- |
| Canvas di luar aplikasi | `bg-[#e9e9e9]` |
| App shell | `mx-auto w-full max-w-[430px] bg-white` |
| Tinggi | `min-h-dvh`, layout utama `flex flex-col` |
| Desktop/tablet mulai `sm` | Margin vertikal 32 px, tinggi minimum 844 px, radius shell 42 px |
| Bayangan shell pada `sm` | `0 24px 70px -30px #00000014` |
| Overflow shell | `overflow-x-clip` |
| Status bar contoh | Tinggi 57 px, waktu dan indikator dekoratif; `aria-hidden` |
| Konten umum | Padding horizontal **16 px** untuk semua lebar (revisi pengguna; sebelumnya 20 px / 24 px pada ≥390 px di HTML) |
| Header daftar/form | Umumnya `pt-3 pb-5`, tombol kembali 44 px bila diperlukan |

Mobile first berarti halaman tetap satu kolom. Pada layar lebar, aplikasi menjadi shell terpusat; belum ada layout dashboard multi-kolom untuk desktop.

### Spacing

| Penggunaan | Nilai yang umum |
| --- | --- |
| Ikon ke label / metadata rapat | 4–8 px |
| Jarak elemen dalam satu baris | 12–16 px |
| Padding kartu daftar | 16 px |
| Padding kartu ringkasan | 20–24 px |
| Jarak antar field | 20–24 px |
| Jarak antar section utama | 24–32 px |
| Jarak antar kartu | 10–16 px |

Gunakan skala ini untuk komponen baru. Nilai yang lebih kecil pada metadata tidak berarti seluruh konten perlu dipadatkan.

### Pengecualian layout yang sudah diterapkan

- Stack kartu Beranda memakai padding horizontal 12 px dan ruang atas 63 px untuk menampilkan lapisan belakang.
- Hero foto Detail Kos memakai padding luar 12 px; konten detail mendapat inset tambahan.
- Header dan footer Detail Kos menggunakan padding horizontal 16 px, sama dengan konten.
- Bottom bar utama pencari/penghuni tidak memiliki padding horizontal. Bottom bar pemilik/admin memakai 8 px. Rinciannya ada pada bagian navigasi.

## 3. Token warna

| Token dokumentasi | Nilai | Penggunaan |
| --- | --- | --- |
| `canvas` | `#e9e9e9` | Latar luar app shell |
| `surface` | `#ffffff` | Halaman, tombol sekunder, sebagian input |
| `surface-muted` | `#f5f5f5` | Ringkasan, filter, empty state, kartu pengantar |
| `surface-card` | `#fafafa` | Kartu daftar dan permukaan dialog |
| `surface-soft` | `#efefef` / `#ededed` | Badge netral dan avatar inisial |
| `ink` | `#181818` | Teks utama body |
| `ink-strong` | `#171717` / hitam | Tombol utama, pilihan aktif, dashboard utama |
| `ink-secondary` | `#737373` | Informasi pendukung yang lebih tegas |
| `ink-muted` | `#858585` | Deskripsi, label sekunder |
| `ink-subtle` | `#929292` / `#999999` | Metadata, bantuan, placeholder |
| `ink-inactive` | `#a1a1a1` | Menu bawah tidak aktif |
| `border` | `#e2e2e2` / `#e7e7e7` | Input dan kartu |
| `divider` | `#eeeeee` / `#e5e5e5` | Pemisah navigasi dan baris informasi |
| `border-action` | `#dedede` | Tombol sekunder |
| `overlay` | `#1a1a1a` pada opacity 40% | Backdrop dialog |

Kartu dashboard gelap memakai teks putih; label pendukung memakai putih dengan opacity sekitar 60–65%. Teks di atas foto memakai overlay gradasi hitam transparan agar tetap terbaca.

Warna abu-abu yang berdekatan di tabel mencatat variasi yang memang ada pada source. Jangan menambah variasi baru tanpa kebutuhan komponen yang jelas.

## 4. Tipografi

Font utama **DM Sans**, dimuat dari Google Fonts dengan bobot 400, 500, 600, dan 700. Fallback: `sans-serif`. Body memakai antialiasing.

| Peran | Ukuran / bobot / tinggi baris yang umum |
| --- | --- |
| Judul halaman daftar/form | 25–26 px, semibold, 32 px |
| Judul dashboard | 28 px, semibold, 36 px |
| Judul section | 20–21 px, semibold, 28 px |
| Judul kartu | 18–21 px, medium/semibold, 27–28 px |
| Judul hero Detail Kos | 34 px, semibold, 35 px |
| Angka utama dashboard admin | 44 px, medium, 48 px |
| Angka/nominal ringkasan | 27–32 px, medium, 36–40 px |
| Isi form dan tombol | 12–14 px, regular/medium, 20–24 px |
| Deskripsi | 12–14 px, regular, 24 px |
| Metadata/bantuan | 10–12 px, regular, 16–24 px |
| Label bottom bar | 10 px, medium, 16 px |

Judul besar memakai letter spacing negatif sekitar −0.4 sampai −1 px. Angka besar dapat memakai hingga −1.5 px. Jangan menerapkan tracking rapat pada teks bantuan.

Gunakan `break-words` untuk nama panjang, `break-all` untuk email/nomor panjang bila diperlukan, dan `min-w-0` pada kolom fleksibel. Angka statistik yang dibandingkan secara horizontal dapat memakai `tabular-nums`.

## 5. Bentuk, garis, dan elevasi

| Komponen | Radius umum |
| --- | --- |
| Tombol utama/sekunder, chip, badge, avatar | `rounded-full` |
| Input/select | 17–18 px |
| Pemilih lokasi/kos | 19–20 px |
| Wadah ikon kecil | 15–18 px |
| Kartu daftar teks | 21–24 px |
| Kartu kos bergambar | 24–25 px |
| Kartu pengantar/promosi | 23–26 px |
| Ringkasan utama dashboard | 28 px |
| Hero foto Detail Kos | 29 px |
| Stack kartu Beranda | 30 px |
| Dialog | 32 px |

Garis umum 1 px dan abu-abu muda. Kartu daftar biasanya tidak memakai bayangan. Bayangan lebih terlihat pada shell desktop, stack kartu, dialog, dan toast.

## 6. Ikon dan fotografi

### Ikon

Ikon memakai SVG inline melalui `<symbol>` dan `<use>`, umumnya `viewBox="0 0 24 24"`, `fill-none`, serta `stroke-current`.

- Stroke umum 1.5 px; ikon navigasi umumnya 1.7 px.
- Ukuran ikon kecil 14–16 px, ikon standar 20 px, ikon pengantar 24–32 px.
- Beranda dan Dashboard menggunakan ikon `house`.
- Ikon hati menjadi penanda favorit; state tersimpan memakai isi/permukaan yang lebih tegas.
- Tipe kos Putra/Putri/Campur menggunakan simbol figur manusia yang sekeluarga, bukan simbol gender tunggal.
- Ikon dekoratif disembunyikan dari pembaca layar; kontrol ikon diberi nama aksesibel.

### Foto

Aset aktif menggambarkan kos kelas menengah yang rapi: kamar ringkas, kasur single, meja belajar, pencahayaan alami, dan furnitur kayu muda. Nama, wilayah, harga, serta fasilitas tetap data contoh.

Sumber aset dicatat pada [assets/sources.md](<C:/Users/LABA/Documents/Tugas/Semester 5/PEMMOB/UAS/assets/sources.md>). Foto remote berasal dari URL Rukita yang tercantum di source; file `*-premium.jpg` bukan aset aktif.

Foto menggunakan `object-cover`. Rasio mengikuti konteks: kartu kos pemilik sekitar 1.65–1.9, daftar admin 1.8, stack Beranda 0.842, dan hero Detail Kos 0.826. Foto form dapat dipreview, diganti, atau dihapus. Tanpa foto, gunakan placeholder rumah monokrom.

## 7. Komponen inti

### Tombol dan kontrol ikon

| Varian | Spesifikasi |
| --- | --- |
| Primary | Pil hitam `#171717`, teks putih, tinggi umum 44–48 px |
| Secondary | Pil putih/transparan, border `#dedede`, teks gelap |
| Tertiary | Teks/ikon abu-abu; aksi kecil dapat memakai underline |
| Icon button | Lingkaran, ukuran umum 40–44 px |
| CTA Detail Kos | Tinggi minimum 56 px, dipasangkan dengan harga bulanan |
| Disabled | Opacity/teks diredupkan, `disabled`, dan alasan bila aksi diblokir |

Tampilan aksi Hapus tetap monokrom. Konfirmasi dan kalimat dampaknya membedakan aksi destruktif. Jangan hanya mengubah warna untuk menyampaikan risiko.

### Input dan pilihan

- Input umumnya tinggi minimum 52 px, border `#e2e2e2`, radius 17 px, padding horizontal 16 px, dan vertikal 12 px.
- Label 13 px dengan penanda wajib yang lebih redup.
- Search input memakai ikon kiri dan padding kiri 44 px.
- Select memakai permukaan putih atau `#f5f5f5`; sebagian memakai chevron khusus.
- Radio chip: pilihan aktif hitam/putih, pilihan lain putih dengan border.
- Checkbox fasilitas: bentuk pil dengan indikator centang; mendukung pilihan jamak.
- Error muncul dekat field, memakai `role="alert"` dan `aria-invalid`; border/ring menjadi lebih tegas tanpa menambah aksen warna.
- Nominal Rupiah memakai awalan `Rp` dan preview nilai terformat.
- Form memakai footer sticky Simpan/Batal; bottom navigation tidak tampil saat mengisi form.

### Kartu kos

Foto membentuk area utama. Informasi berikutnya berurutan: lokasi, nama, harga atau statistik kamar, lalu aksi. Badge tipe kos dan tombol hati berada di area foto bila sesuai konteks.

Kartu pencari menonjolkan harga dan fasilitas. Kartu pemilik menonjolkan jumlah total/kosong/terisi. Kartu admin menambahkan pemilik, rating, dan status tampil di pencarian.

### Kartu daftar teks

Penghuni, user, barang, dan pembayaran memakai pola yang sama: ikon/avatar inisial, judul, metadata, pemisah tipis, informasi utama, lalu aksi. Foto tidak dibutuhkan untuk data administratif.

Badge tidak boleh menggantikan label yang penting. Bedakan status akun, verifikasi pemilik, ketersediaan kamar, kondisi barang, dan status penghuni sebagai konsep yang terpisah.

### Ringkasan dan statistik

Kartu hitam menonjolkan nominal pembayaran atau jumlah pengguna. Kartu abu-abu dipakai untuk ringkasan pendukung. Statistik dua/tiga kolom umumnya rata tengah dengan divider tipis.

**Pengecualian dashboard admin:** rincian role Pencari/Pemilik/Admin memakai `flex justify-between`, dengan kelompok kiri rata kiri, tengah rata tengah, dan kanan rata kanan. Ini mengikuti keputusan desain yang sudah diterapkan pada source.

### Dialog / bottom sheet

Komponen bersama adalah native `<dialog id="app-dialog">` dengan `showDialog(title, content, variant)`.

- Mobile: menempel di bawah, lebar penuh hingga maksimum 430 px, sudut atas 32 px, tinggi maksimum 90dvh.
- Mulai `sm`: berjarak 24 px dari bawah, lebar `calc(100% - 48px)` hingga maksimum shell, semua sudut 32 px, tinggi maksimum 85dvh.
- Backdrop gelap 40% dengan blur 6 px.
- Handle dekoratif di atas, label kecil Temu Kos, judul 26 px, dan tombol tutup 40 px.
- Padding isi 20 px; padding bawah minimum 28 px atau safe area.
- Detail, filter, konfirmasi, lokasi, dan moderasi memakai komponen yang sama.
- Varian galeri menghilangkan handle, menampilkan foto tanpa padding, dan menempatkan tombol tutup di atas foto.
- Konfirmasi menampilkan objek yang akan diubah, dampak tindakan, Batal, dan satu tombol konfirmasi.

### Toast dan empty state

Toast berupa pil `#262626` dengan teks putih 13 px, posisi fixed rata tengah di bawah, `z-50`, dan `role="status"`. Pesan tampil sekitar 2.6 detik.

Empty state memakai kartu abu-abu, ikon netral, judul singkat, deskripsi, dan aksi pemulihan yang relevan. Bedakan data belum ada, hasil filter kosong, tidak ada akses/relasi, dan seluruh pekerjaan selesai.

## 8. Navigasi bawah dan footer aksi

### Aturan bersama

Bottom navigation memakai `sticky bottom-0 z-40`, latar putih opacity 95%, blur, serta garis atas `#eeeeee`.

- Lima kolom sama lebar: `grid grid-cols-5`.
- Semua item di tengah kolom: `[&>*]:justify-self-center`.
- Lebar target minimum 44 px dan tinggi item minimum 44 px.
- Ikon di atas label dengan gap 4 px; ikon 20 px, label 10 px.
- Item ketiga tepat di tengah. Jangan menggeser item pertama/terakhir ke tepi secara khusus.
- Padding atas 12 px; bawah `max(16px, env(safe-area-inset-bottom))`.
- Menu aktif memakai teks/ikon gelap; lainnya `#a1a1a1`.
- Gunakan `aria-current="page"` untuk halaman aktif atau `location` untuk konteks induknya.

### Menu per role

| Konteks | Urutan menu |
| --- | --- |
| Pencari/penghuni | Beranda · Cari · Kos Saya · Favorit · Profil |
| Pemilik | Dashboard · Kamar · Penghuni · Pembayaran · Profil |
| Super Admin | Dashboard · Verifikasi · User · Kos · Profil |

### Padding horizontal: kondisi terbaru

| Navigasi | Padding horizontal |
| --- | --- |
| `#main-navigation`, pencari/penghuni | **0 px**; `px-5` dan `min-[390px]:px-6` sudah dihapus |
| Navigasi pemilik dan admin | **8 px** untuk semua lebar (revisi pengguna; sebelumnya 20/24 px) |

Nilai di atas adalah keputusan terbaru untuk aplikasi Flutter; `index.html` masih memakai 20/24 px dan tidak diubah. Jangan menyamakan semua bar menjadi tanpa padding tanpa perubahan desain yang disetujui. Di Flutter, nilai diatur oleh `gutter()` (konten) dan `navGutter()` (bar pemilik/admin) pada `flutter_app/lib/app/theme.dart`.

Detail Kos mengganti menu dengan footer harga dan Hubungi WhatsApp. Form serta Detail Barang memakai footer aksi tersendiri. Footer aksi bukan bottom navigation dan tetap memiliki padding horizontalnya sendiri.

## 9. Gerak dan interaksi

| Elemen | Perilaku saat ini |
| --- | --- |
| Stack kartu Beranda | HTML: 560 ms, `cubic-bezier(.22,1,.36,1)`. **Flutter (revisi pengguna):** kartu depan mengikuti jari saat digeser; dilepas melewati ±28% lebar atau dilempar cepat → keluar ke arah geseran (kiri **atau kanan**) ±200–420 ms ease-out; geseran pendek kembali ke tengah dengan pegas |
| Lapisan stack | Kartu belakang naik 18/34 px dengan scale 0.94/0.88 dan maju bertahap sebanding jarak geser; kartu depan berotasi ringan searah geseran (poros bawah); kartu yang didaur ulang muncul perlahan di belakang (320 ms). Ketukan kartu/titik keluar ke kiri |
| Persiapan foto | Foto kartu berikutnya didecode sebelum pergantian |
| Busy state | Interaksi pergantian dikunci selama transisi; kartu belakang dibuat inert |
| Dialog | Opacity dan translate, 300 ms, ease-out, dengan transition discrete |
| Toast | Opacity/transform, 200 ms |
| Favorit dan tombol | Transisi warna sederhana |
| Routing | Pergantian kontainer lewat hash; scroll kembali ke atas dan fokus ke heading pada banyak halaman |

Gunakan `motion-reduce:transition-none` dan helper `reduceMotion()` untuk menghormati preferensi reduced motion. Jangan menambah animasi dekoratif ke daftar administratif.

Klik permukaan stack Beranda mengganti kos berikutnya. Tombol panah membuka Detail Kos; tombol hati mengubah favorit. “Mau ngekos di mana?” membuka sheet lokasi, sedangkan menu Cari membuka halaman pencarian tersendiri.

## 10. Pola halaman yang sudah ada

### Pencari dan penghuni

| Halaman / route | Pola utama |
| --- | --- |
| Beranda — `#home` | Sapaan, stack foto, pemilih lokasi, pilihan kos, kartu checklist, penutup ringan |
| Cari — `#search` | Search, filter lokasi/tipe/harga/fasilitas, urutan hasil, kartu kos |
| Detail Kos — `#detail/:id` | Hero foto, statistik tiga kolom, deskripsi, fasilitas, kamar tersedia, galeri, lokasi, pengelola, ulasan, FAQ, CTA WhatsApp |
| Favorit — `#favorites` | Kos tersimpan dan empty state |
| Profil — `#profile` | Identitas, favorit/ulasan, hubungan penghuni, bantuan, akses demo pemilik/admin, logout demo |
| Kos Saya — `#my-kos` | Tempat tinggal aktif, kamar, informasi pengelola, akses barang pribadi |
| Daftar Barang — `#items` | Ringkasan, tambah, pencarian, filter kategori/kondisi, kartu barang |
| Detail Barang — `#items/view/:id` | Identitas barang, jumlah, kondisi, tanggal beli, konteks kamar, ubah/hapus |
| Form Barang — `#items/new`, `#items/edit/:id` | Nama, kategori, jumlah, kondisi, tanggal beli |

Tiga statistik Detail Kos menempatkan nilai luas kamar, jumlah kamar tersedia, dan ikon tipe kos di tengah kolomnya. Section kalkulasi biaya ngekos yang sebelumnya dihapus bukan bagian halaman aktif.

### Pemilik

| Halaman / route | Pola utama |
| --- | --- |
| Dashboard — `#owner` | Pembayaran bulan ini, kamar kosong/terisi, pengingat belum bayar, kos yang dikelola |
| Daftar Kos — `#owner/homes` | Ringkasan kos/kamar, search, sort, kartu bergambar |
| Form Kos — `#owner/homes/new`, `#owner/homes/edit/:id` | Foto, nama, tipe, WhatsApp, wilayah, alamat, titik peta |
| Daftar Kamar — `#owner/rooms`, `#owner/rooms/:homeId` | Pemilih kos, statistik, search nomor/tipe, filter status, kartu kamar |
| Form Kamar — `#owner/room-form/new/:homeId?`, `#owner/room-form/edit/:homeId/:roomId` | Kos, nomor, tipe, harga, fasilitas, informasi status otomatis |
| Daftar Penghuni — `#owner/residents`, `#owner/residents/:homeId` | Search nama, filter Aktif/Sudah Keluar, data kamar dan tanggal tinggal |
| Form Penghuni — `#owner/resident-form/new/:homeId?`, `#owner/resident-form/edit/:id` | Data pribadi, tanggal masuk, kamar, akun pencari opsional |
| Daftar Pembayaran — `#owner/payments`, `#owner/payments/:homeId` | Pilih kos/bulan, search penghuni, total nominal, kartu pembayaran |
| Form Pembayaran — `#owner/payment-form/new/:homeId?/:residentId?`, `#owner/payment-form/edit/:id` | Kos/penghuni, bulan sewa, nominal, tanggal bayar |
| Belum Bayar — `#owner/unpaid`, `#owner/unpaid/:homeId` | Bulan berjalan, daftar penghuni aktif tanpa catatan pembayaran, CTA dengan prefill |

### Super Admin

| Halaman / route | Pola utama |
| --- | --- |
| Dashboard — `#admin` | Akun per role, jumlah kos/pemilik terverifikasi, antrean verifikasi, akses pengelolaan |
| Verifikasi — `#admin/verification` | Search, Menunggu/Disetujui/Ditolak, detail pengajuan, konfirmasi keputusan |
| Kelola User — `#admin/users` | Search, filter role/status, detail, aktif/nonaktif, hapus dengan pembatasan |
| Kelola Kos — `#admin/homes` | Semua kos, search kos/pemilik/wilayah, detail, moderasi ulasan, hapus dengan pembatasan |

Login dan Registrasi belum dibuat pada implementasi yang didokumentasikan. Akses role saat ini berupa konteks demo dari Profil, bukan autentikasi produksi.

## 11. State dan aturan yang memengaruhi UI

| Konteks | Aturan tampilan/interaksi |
| --- | --- |
| Ketersediaan kamar | Mengikuti `activeOccupant`; tidak diedit lewat pilihan status pada form kamar |
| Pencarian kos | Pemilik terverifikasi dan aktif, dengan minimal satu kamar kosong |
| Penghuni | Kamar kosong ditawarkan saat tambah; kamar saat ini tetap tersedia saat ubah |
| Penghuni keluar | Tanggal keluar dikonfirmasi; kamar kosong kembali dan riwayat tetap tersimpan |
| Pembayaran | Pasangan penghuni/bulan harus unik; nominal awal mengikuti harga kamar dan dapat diubah |
| Belum bayar | Hanya penghuni aktif tanpa catatan pembayaran bulan berjalan; bukan kalkulasi sisa tagihan parsial |
| Barang | Milik penghuni yang terhubung ke akun aktif pada konteks Kos Saya |
| Verifikasi pemilik | Status pending/approved/rejected terpisah dari status aktif akun |
| Super Admin | Tidak dapat dinonaktifkan atau dihapus |
| Hapus user | Diblokir bila masih memiliki kos; hubungan akun penghuni dilepas tanpa menghapus riwayat tinggal/barang/pembayaran |
| Hapus kos | Diblokir bila masih memiliki kamar atau riwayat terkait |
| Moderasi ulasan | Hapus memakai konfirmasi; rating dan jumlah ulasan dihitung kembali |

Data demo memakai `localStorage` untuk sesi, favorit, ulasan, barang, properti, kamar, penghuni, pembayaran, keputusan verifikasi, status pengguna, serta moderasi admin. Bila penyimpanan gagal, beberapa aksi tetap berlaku pada sesi dan memberi pesan yang menjelaskan keterbatasan tersebut.

Nominal memakai Rupiah dengan format Indonesia; tanggal umumnya `dd MMM yyyy`. Bulan berjalan pada modul pengelolaan mengikuti zona Asia/Makassar. Periode sewa dibedakan dari tanggal bayar.

## 12. Aksesibilitas dan feedback

Pola yang sudah dipakai meliputi label field, `sr-only`, nama aksesibel pada tombol ikon, `aria-current`, `aria-pressed`, `aria-live`, `role="status"`, `role="alert"`, fokus ke heading, dan focus outline yang terlihat.

Native dialog memberi konteks modal dan pembatasan fokus. Tombol Batal pada konfirmasi umumnya menerima fokus terlebih dahulu. Alasan aksi disabled ditampilkan sebagai teks, dan pada beberapa komponen dihubungkan melalui `aria-describedby`.

Sebagian metadata masih 10–11 px dan sebagian kontrol ikon 36–40 px. Kontras, pembesaran teks, serta ukuran target sentuh belum dinyatakan lolos audit. Jangan menyebut seluruh UI sudah memenuhi standar aksesibilitas berdasarkan penggunaan atribut saja.

## 13. Pedoman implementasi dan perluasan

1. Pertahankan utility Tailwind sebagai cara styling; source saat ini memakai Tailwind Browser v4 dari CDN.
2. Pakai kembali symbol ikon, `icon()`, `showDialog()`, `toast()`, format Rupiah/tanggal, dan pola kartu/form yang sudah ada.
3. Pertahankan lima kolom navigasi dan state aktif yang sesuai konteks. Ikuti pengecualian padding `main-navigation` yang tercatat di atas.
4. Pilih varian kartu/radius yang sudah tersedia. Dokumentasi ini tidak mengharuskan refactor seluruh nilai lama menjadi satu radius.
5. Batasi perubahan pada halaman yang sedang diiterasi; autentikasi dan halaman tambahan tidak dianggap selesai hanya karena ada entry pada PRD.
6. Saat dipindahkan ke Flutter, petakan fondasi ke theme, komponen berulang ke widget bersama, dan halaman ke Page terpisah. Hash routing dan struktur satu file HTML adalah mekanisme prototipe.

Dokumentasi ini disusun dari pembacaan source, bukan dari pengujian browser atau audit otomatis. Pembaruan dokumen tidak mengubah tampilan `index.html`.
