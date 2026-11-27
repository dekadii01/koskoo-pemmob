# Articles — Design Style & Design System

Dokumentasi gaya visual dan komponen UI aplikasi membaca **Articles**. Sumber implementasi saat ini adalah [`reference-ui.html`](./reference-ui.html), dengan referensi visual screen tengah dari gambar desain. Bagian lanjutan daftar artikel, catatan penutup, dan navigasi bawah merupakan pengembangan yang mengikuti gaya referensi.

Nilai di bawah mencatat implementasi saat ini. Rekomendasi untuk pengembangan ditandai secara terpisah; dokumentasi ini bukan pernyataan bahwa desain sudah lolos pengujian visual atau aksesibilitas.

## 1. Arah visual

**Tenang, minimal, dan berorientasi pada konten.** Latar putih, permukaan kartu abu-abu sangat muda, teks gelap, dan ruang kosong membentuk hierarki utama. Aksen pink dipakai selektif pada aktivitas membaca dan status bookmark.

- Gunakan satu kolom agar alur membaca terasa natural di ponsel.
- Bedakan kelompok konten melalui jarak dan warna permukaan, bukan garis atau bayangan yang dominan.
- Gunakan sudut membulat besar untuk kartu dan bentuk pil untuk kontrol.
- Utamakan judul artikel; metadata memiliki bobot dan warna lebih ringan.
- Pertahankan elemen statistik bergaya pixel sebagai ciri khas, sementara teks antarmuka memakai sans-serif.
- Hindari gradien, warna aksen tambahan yang dominan, dan dekorasi yang bersaing dengan konten.

## 2. Layout dan responsive

Pendekatan **mobile-first**: aturan dasar berlaku untuk layar kecil, lalu penyesuaian ditambahkan pada breakpoint yang lebih besar. Ukuran dalam tabel menggunakan CSS pixel.

| Area | Spesifikasi saat ini | Tailwind |
| --- | --- | --- |
| App shell | Lebar 100%, maksimum 440 px, rata tengah | `w-full max-w-[440px] mx-auto` |
| Tinggi minimum | Mengikuti tinggi viewport dinamis | `min-h-dvh` |
| Padding horizontal, <390 px | 20 px | `px-5` |
| Padding horizontal, ≥390 px | 24 px | `min-[390px]:px-6` |
| Header mobile | Padding atas 48 px, bawah 20 px | `pt-12 pb-5` |
| Header, ≥640 px | Padding atas 40 px | `sm:pt-10` |
| App shell, ≥640 px | Margin vertikal 32 px, radius 36 px | `sm:my-8 sm:rounded-[36px]` |
| Latar luar, ≥640 px | Abu-abu `#e9eaec` | `sm:bg-[#e9eaec]` |
| Navigasi bawah | Sticky ke bawah, lapisan 10 | `sticky bottom-0 z-10` |
| Safe area bawah | Nilai terbesar antara 16 px dan inset perangkat | `pb-[max(16px,env(safe-area-inset-bottom))]` |

Urutan halaman: **header → statistik membaca → filter → daftar artikel → catatan penutup → navigasi bawah**.

Pada layar besar, pengalaman tetap berupa kolom aplikasi yang ringkas. Jangan otomatis mengubahnya menjadi dashboard multikolom. Jika menambah komponen, gunakan lebar fleksibel, teks yang dapat membungkus, dan hindari tinggi tetap pada konten teks.

## 3. Token warna

Nama token merupakan alias dokumentasi untuk nilai yang digunakan dalam utility Tailwind; belum berupa variabel CSS atau konfigurasi tema.

| Token semantik | Nilai | Penggunaan |
| --- | --- | --- |
| `canvas` | `#ffffff` | Permukaan aplikasi, pilihan periode aktif |
| `canvas-outer` | `#e9eaec` | Latar luar pada layar besar |
| `surface` | `#f7f7f7` | Kartu statistik, kartu artikel, hover menu |
| `surface-control` | `#f4f4f2` | Tombol ikon header |
| `surface-segment` | `#eae9e6` | Track pilihan Day / Week / Month |
| `text-primary` | `#111111` | Judul halaman, judul artikel, nama penulis |
| `text-secondary` | `#747472` | Label statistik |
| `text-body-muted` | `#777774` | Cuplikan bacaan dan ikon bookmark default |
| `text-muted` | `#92928f` | Tanggal dan label pendukung |
| `text-subtle` | `#a1a19e` | Kategori, durasi, navigasi nonaktif |
| `border-control` | `#dededc` | Filter dan tombol sekunder |
| `border-divider` | `#e7e7e5` | Pemisah konten artikel |
| `border-navigation` | `#efefed` | Garis atas navigasi |
| `action-primary` | `#292a36` | Tombol Continue |
| `selection-active` | `#000000` | Filter aktif |
| `accent` | `#ff3975` | Batang grafik unggulan, bookmark terpilih |
| `accent-soft` | `#ffdae5` | Isi bookmark terpilih, seleksi teks |
| `chart-default` | `#afb1b9` | Batang grafik reguler |
| `chart-muted` | `#d4d5d9` | Batang Today / periode parsial |

Avatar inisial boleh menggunakan pastel lembut: hijau `#e4e7df` dengan teks `#5d6e50`, atau ungu `#e8dfe9` dengan teks `#8b6d90`. Batasi warna ini pada identitas penulis.

## 4. Tipografi

Font utama: **Inter**, fallback `sans-serif`, bobot 400, 500, 600, dan 700. Font statistik: **Pixelify Sans**, fallback `monospace`, bobot 500. Font dimuat melalui Google Fonts.

| Peran | Font | Ukuran / line-height | Bobot | Letter spacing |
| --- | --- | --- | --- | --- |
| Judul halaman | Inter | 30 / 40 px | 700 | -1.3 px |
| Angka statistik | Pixelify Sans | 42 / 48 px | 500 | -2 px |
| Judul artikel | Inter | 19 / 25 px | 500 | -0.5 px |
| Tanggal / label statistik | Inter | 13 / 20 px | 500 | Normal |
| Isi cuplikan artikel | Inter | 13 / 24 px | 400 | Normal |
| Nama penulis | Inter | 12 / 20 px | 600 | Normal |
| Metadata artikel | Inter | 12 / 20 px | 400 | Normal |
| Tombol artikel | Inter | 12 / 20 px | 500 | Normal |
| Filter, <390 px | Inter | 11 / 20 px | 500 | Normal |
| Filter, ≥390 px | Inter | 12 / 20 px | 500 | Normal |
| Pilihan periode | Inter | 11 / 20 px | 500 | Normal |
| Label navigasi | Inter | 10 / 16 px | 500 | Normal |
| Label grafik | Inter | 9 / 16 px | 400; Today 600 | Normal |

Ukuran metadata yang kecil mengikuti slicing. **Rekomendasi pengembangan:** evaluasi keterbacaan pada perangkat nyata, gunakan `rem` agar ukuran mengikuti preferensi pengguna, dan perbesar teks sekunder bila diperlukan. Pertahankan perbedaan hierarki ketika ukuran diperbesar.

## 5. Spacing, radius, border, dan elevation

Gunakan skala dasar 4 px untuk jarak umum. Nilai khusus dipertahankan bila diperlukan untuk kesesuaian referensi.

| Nilai | Penggunaan |
| --- | --- |
| 4 px | Jarak ikon–label navigasi, jarak judul–tanggal |
| 6–8 px | Jarak antar filter; 8 px untuk avatar–nama dan ikon–teks |
| 12 px | Jarak antar kartu, jarak sebelum judul dan baris aksi |
| 14 px | Jarak filter ke daftar artikel |
| 15 px | Jarak statistik ke area filter |
| 16 px | Padding kartu |
| 20–24 px | Padding horizontal halaman |
| 28–32 px | Ruang catatan penutup |

| Elemen | Radius / border / shadow |
| --- | --- |
| Kartu statistik dan artikel | Radius 21 px; tanpa border atau shadow |
| App shell desktop | Radius 36 px; shadow `0 16px 80px #00000008` |
| Tombol dan filter | `rounded-full`; border 1 px untuk varian outline |
| Avatar | Radius 7 px |
| Menu opsi | Radius 16 px; border 1 px `#e9e9e7`; `shadow-lg` |
| Segmen periode aktif | Putih; `shadow-sm` |
| Navigasi bawah | Border atas 1 px; putih 95%; `backdrop-blur-xl` |

## 6. Komponen

### Header

Judul dan tanggal berada di kiri; dua kontrol lingkaran berada di kanan. Kontrol berukuran 40 × 40 px dengan jarak 8 px. Ikon pencarian berukuran 19 px. Chevron ganda di samping judul saat ini bersifat dekoratif.

Menu opsi menggunakan elemen native `details` / `summary`, tampil di bawah sisi kanan kontrol, dengan lebar 176 px dan lapisan 20. Ikon pencarian saat ini hanya menuju daftar artikel; belum menyediakan pencarian teks.

### Reading time card

Kartu terdiri atas label dan segmented control pada baris pertama, angka statistik, keterangan periode, lalu visualisasi aktivitas.

- Default: **Week**.
- Segmented control memiliki padding luar 3 px; tiap pilihan memiliki padding horizontal 12 px dan vertikal 2 px.
- Week: tujuh kolom, tinggi area grafik 65 px, gap 20 px, batang rata bawah.
- Month: empat kolom dengan tinggi area grafik 56 px.
- Day: progress bar setinggi 12 px dengan track `#e6e6e8`.
- Batang unggulan memakai pink; batang lain tetap netral. Label Today ditebalkan.
- Tooltip kecil di atas batang unggulan menampilkan durasi.

Nilai dan tinggi grafik saat ini merupakan data contoh statis. Teks **“3h 83m”** dipertahankan dari referensi visual; pada integrasi data nyata, normalisasi durasi dan hitung total, rata-rata, label, serta grafik dari sumber data yang sama.

### Filter pill

Pilihan: **All**, **In progress**, **Saved**, **Audio**. Gunakan satu pilihan aktif dalam satu grup radio.

| State | Tampilan |
| --- | --- |
| Default | Putih, teks gelap, border `#dededc` |
| Selected | Hitam, teks putih, border hitam |
| Keyboard focus | Outline 2 px pada label |

Padding vertikal 7 px; horizontal 11 px, menjadi 13 px pada viewport ≥390 px. Filter menampilkan artikel berdasarkan atribut progres, checkbox bookmark, atau atribut audio.

### Article card

Anatomi kartu: **avatar + penulis + kategori → judul → durasi / metadata audio → aksi baca + bookmark → cuplikan opsional**.

- Avatar 24 × 24 px, foto dengan `object-cover` atau inisial pastel.
- Padding 16 px dan jarak antar kartu 12 px.
- Judul dapat membungkus tanpa pemotongan tetap.
- Continue: pil gelap, ikon panah 16 px, teks durasi tersisa lebih redup.
- Start reading: pil outline, padding horizontal 14 px dan vertikal 8 px.
- Bookmark: area kontrol 36 × 36 px, ikon 20 px.
- Bookmark aktif: outline pink dengan isi pink muda.
- Cuplikan muncul melalui target URL hash, dengan divider atas dan line-height longgar.

Bookmark dan filter memakai state HTML lokal; belum ada penyimpanan lintas reload. Metadata Audio merupakan contoh tampilan; pemutar audio belum tersedia.

### Navigasi bawah

Tiga item: **Articles**, **Activity**, **For you**. Setiap item memiliki lebar 80 px, ikon 20 px, dan jarak ikon–label 4 px. Articles ditandai sebagai halaman aktif dengan teks gelap dan `aria-current="page"`; item lain berwarna redup.

Saat ini setiap item merupakan anchor ke bagian halaman. Jika dikembangkan menjadi beberapa halaman, ubah penanda aktif mengikuti rute yang sedang dibuka.

### Catatan penutup

Konten rata tengah dengan simbol kecil, kalimat utama pendek, dan satu baris pendukung. Pertahankan nada yang ringan, seperti “A little time, well read.” Hindari pesan yang memberi tekanan untuk mengejar target.

## 7. Ikon dan aset

Gunakan SVG outline dengan `viewBox="0 0 24 24"`, `fill-none`, dan `stroke-current`. Ketebalan garis umum 1.5–1.8 px; chevron judul menggunakan 2.5 px. Ikon menggunakan keluarga bentuk yang sama: search, bookmark, arrow, headphones, book, dan chart.

Foto avatar saat ini berasal dari layanan placeholder eksternal. Ganti dengan aset penulis saat integrasi; gunakan avatar inisial sebagai fallback. Jangan menjadikan ketersediaan foto sebagai syarat agar baris penulis tetap rapi.

## 8. Interaksi dan aksesibilitas

Implementasi menggunakan HTML semantik dan utility Tailwind: radio untuk pilihan tunggal, checkbox untuk bookmark, `details` untuk menu, serta anchor dan `:target` untuk cuplikan. State visual menggunakan varian `has-[:checked]`, `has-[:focus-visible]`, dan `target:block`.

- Gunakan `header`, `main`, `section`, `article`, dan `nav` sesuai perannya.
- Beri nama aksesibel pada kontrol ikon dan legend pada grup radio.
- Pertahankan input `sr-only` agar tetap tersedia untuk keyboard dan pembaca layar.
- Sediakan ringkasan tekstual untuk grafik dan nilai ARIA untuk progress meter.
- Jangan memakai warna sebagai satu-satunya penanda pilihan; sertakan checked state dan perubahan bentuk/isi yang jelas.
- Jangan menghilangkan focus indicator ketika menambah komponen.

**Rekomendasi sebelum produksi:** ukur kontras teks abu-abu, perbesar target sentuh menuju minimal 44 × 44 px, uji urutan fokus, dan uji pembesaran teks. Kontrol 36–40 px serta beberapa metadata 9–12 px pada slicing belum memenuhi target rekomendasi tersebut.

## 9. Aturan implementasi dan perluasan

1. Gunakan utility Tailwind untuk styling, termasuk arbitrary values bila ukuran tidak tersedia pada skala default.
2. Hindari inline `style`, blok `<style>`, CSS terpisah, atau JavaScript yang mengubah styling untuk mempertahankan pola implementasi slicing.
3. Gunakan token semantik di dokumentasi ini sebagai rujukan agar nilai warna dan ukuran tidak berkembang tanpa aturan.
4. Tambahkan konten baru dengan pola kartu, tipografi, radius, dan spacing yang sudah ada.
5. Batasi pink pada penekanan statistik dan status; aksi utama tetap gelap.
6. Pertahankan tampilan default yang tenang tanpa animasi dekoratif. Jika menambah transisi, hormati preferensi reduced motion.
7. Saat filter dapat menghasilkan nol artikel, tambahkan empty state yang menjelaskan kondisi dan memberi jalan kembali ke All. Empty state belum diimplementasikan.
8. Pisahkan data contoh dari data aktual saat integrasi. Simpan bookmark, hitung statistik, dan tangani status audio sesuai kemampuan aplikasi yang tersedia.

## 10. Checklist review desain

- [ ] Layout satu kolom dan tidak overflow horizontal pada lebar 320, 390, 440, serta ≥640 px.
- [ ] Padding horizontal berubah dari 20 ke 24 px pada breakpoint 390 px.
- [ ] Kartu memakai permukaan, radius, dan padding yang konsisten.
- [ ] Judul artikel tetap menjadi fokus setelah angka statistik.
- [ ] Filter, pilihan periode, bookmark, menu, dan anchor dapat dioperasikan dengan keyboard.
- [ ] Navigasi bawah dan safe area tidak menutupi konten atau fokus.
- [ ] Font dan avatar memiliki fallback saat sumber eksternal gagal dimuat.
- [ ] Kontras, ukuran teks, target sentuh, serta pembesaran teks diuji pada perangkat nyata.
- [ ] Statistik dan label konsisten saat data nyata dihubungkan.

Pemeriksaan di atas merupakan daftar verifikasi lanjutan, bukan hasil pengujian yang sudah selesai. Perbandingan visual browser belum terverifikasi pada sesi slicing sebelumnya karena koneksi localhost dibatasi.
