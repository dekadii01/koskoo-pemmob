import 'package:sqflite/sqflite.dart';

import '../utils/clock.dart';
import '../utils/password.dart';

/// Data contoh, dijalankan **sekali** di `onCreate` database baru.
///
/// Tanggal dibuat relatif terhadap hari pertama aplikasi dibuka (WITA), agar
/// selalu ada contoh "belum bayar bulan berjalan" dan riwayat beberapa bulan.
/// Kredensial demo dicatat di README; password di DB tetap hash + salt.
class SeedData {
  SeedData._();

  static const demoPassword = 'temukos123';

  static Future<void> run(DatabaseExecutor db) async {
    final today = Clock.today();
    final month = Clock.currentMonth();
    String monthStart(int offset) => '${Clock.monthOffset(month, offset)}-01';
    String daysAgo(int n) => Clock.dayOffset(today, -n);
    String payDate(int offset, int day) {
      final candidate = '${Clock.monthOffset(month, offset)}-${day.toString().padLeft(2, '0')}';
      return candidate.compareTo(today) > 0 ? today : candidate;
    }

    Future<int> user(String nama, String email, String role,
        {String aktif = 'aktif', String? verifikasi, String? catatan, String? diverifikasi, String? dibuat}) {
      final salt = PasswordHasher.newSalt();
      return db.insert('users', {
        'nama': nama,
        'email': email,
        'password_hash': PasswordHasher.hash(demoPassword, salt),
        'salt': salt,
        'role': role,
        'status_aktif': aktif,
        'status_verifikasi': verifikasi,
        'catatan_penolakan': catatan,
        'diverifikasi_pada': diverifikasi,
        'dibuat_pada': dibuat ?? daysAgo(120),
      });
    }

    // ------------------------------------------------------------- Users
    await user('Admin Koswata', 'admin@temukos.id', 'admin', dibuat: daysAgo(200));
    final rani = await user('Rani Ayu', 'rani@temukos.id', 'pemilik',
        verifikasi: 'approved', diverifikasi: daysAgo(150), dibuat: daysAgo(160));
    final arif = await user('Arif Wibowo', 'arif@temukos.id', 'pemilik',
        verifikasi: 'approved', diverifikasi: daysAgo(140), dibuat: daysAgo(145));
    final kadek = await user('Kadek Putra', 'kadek@temukos.id', 'pemilik', verifikasi: 'pending', dibuat: daysAgo(3));
    await user('Made Surya', 'made@temukos.id', 'pemilik',
        verifikasi: 'rejected',
        catatan: 'Data kepemilikan kos belum lengkap. Lengkapi dokumen lalu hubungi admin.',
        diverifikasi: daysAgo(10),
        dibuat: daysAgo(14));
    final alya = await user('Alya Putri', 'alya@temukos.id', 'pencari', dibuat: daysAgo(70));
    final nadia = await user('Nadia Paramita', 'nadia@temukos.id', 'pencari');
    final dimas = await user('Dimas Saputra', 'dimas@temukos.id', 'pencari');
    final ayu = await user('Ayu Lestari', 'ayu@temukos.id', 'pencari');
    final rizky = await user('Rizky Pratama', 'rizky@temukos.id', 'pencari');
    final sinta = await user('Sinta Dewi', 'sinta@temukos.id', 'pencari');
    final gede = await user('Gede Wirawan', 'gede@temukos.id', 'pencari', dibuat: daysAgo(130));
    await user('Yoga Pradana', 'yoga@temukos.id', 'pencari', aktif: 'nonaktif');

    // --------------------------------------------------------------- Kos
    Future<int> kos(int owner, String nama, String alamat, String kota, String jenis, String wa, String? foto,
        double lat, double lng, int? luas, String? deskripsi) {
      return db.insert('kos', {
        'owner_id': owner,
        'nama': nama,
        'alamat': alamat,
        'kota': kota,
        'jenis': jenis,
        'no_wa': wa,
        'foto_path': foto,
        'latitude': lat,
        'longitude': lng,
        'luas_kamar': luas,
        'deskripsi': deskripsi,
        'dibuat_pada': daysAgo(150),
      });
    }

    final teduh = await kos(rani, 'Kos Teduh', 'Jl. Tukad Yeh Aya No. 12, Renon, Denpasar', 'Denpasar', 'Campur',
        '081234567801', 'asset:teduh', -8.6854, 115.2322, 16,
        'Ruang istirahat yang tenang setelah hari yang panjang. Kamar berperabot dengan kasur single, lemari, dan meja belajar bernuansa kayu muda. Cocok untuk mahasiswa atau pekerja yang ingin tinggal praktis di area Renon.');
    final ruang = await kos(arif, 'Kos Ruang', 'Jl. Uluwatu No. 8, Jimbaran, Badung', 'Badung', 'Putri',
        '081234567802', 'asset:ruang', -8.7905, 115.1643, 18,
        'Kamar berperabot sederhana dengan meja belajar, penyimpanan rapi, dan cahaya alami. Lingkungan Jimbaran menjadi pilihan untuk kamu yang mencari tempat pulang nyaman dengan kebutuhan harian di sekitar.');
    final sela = await kos(arif, 'Kos Sela', 'Jl. Raya Sukawati No. 21, Sukawati, Gianyar', 'Gianyar', 'Putra',
        '081234567803', 'asset:sela', -8.5985, 115.2824, 15,
        'Tempat sederhana untuk istirahat, belajar, dan memulai hari. Kamar berperabot dengan nuansa putih dan abu-abu, ditambah akses ke dapur bersama untuk kebutuhan sehari-hari.');
    final lumbung = await kos(rani, 'Kos Lumbung', 'Jl. Gajah Mada No. 5, Kediri, Tabanan', 'Tabanan', 'Putri',
        '081234567804', 'asset:sela', -8.5560, 115.1210, 14,
        'Kos tenang di dekat pusat kota Tabanan. Kamar ringkas dengan jendela lebar, cocok untuk pekerja dan mahasiswa yang ingin suasana lebih santai.');
    final pesisir = await kos(kadek, 'Kos Pesisir', 'Jl. Pantai Penimbangan No. 3, Baktiseraga, Buleleng', 'Buleleng',
        'Campur', '081234567805', 'asset:ruang', -8.1080, 115.0730, 15,
        'Kos dekat pantai di Singaraja dengan kamar sederhana dan lingkungan yang akrab dengan keseharian mahasiswa.');
    // Kos tanpa kamar: contoh penghapusan yang diizinkan.
    await kos(rani, 'Kos Bukit Asri', 'Jl. Pulau Moyo No. 40, Pedungan, Denpasar', 'Denpasar', 'Campur',
        '081234567806', null, -8.7020, 115.2120, null, null);

    // ------------------------------------------------------------- Kamar
    const full = 'AC|Wi-Fi|KM dalam|Parkir motor|Kasur|Lemari|Meja belajar';
    Future<int> kamar(int kosId, String nomor, String tipe, int harga, String fasilitas) =>
        db.insert('kamar', {'kos_id': kosId, 'nomor': nomor, 'tipe': tipe, 'harga': harga, 'fasilitas': fasilitas});

    final a1 = await kamar(teduh, 'A1', 'AC', 1200000, full);
    final a2 = await kamar(teduh, 'A2', 'AC', 1400000, full);
    await kamar(teduh, 'A3', 'Non-AC', 1000000, 'Wi-Fi|Parkir motor|Kasur|Lemari');
    final a4 = await kamar(teduh, 'A4', 'Non-AC', 1100000, 'Wi-Fi|KM dalam|Kasur|Lemari|Meja belajar');
    final a5 = await kamar(teduh, 'A5', 'Non-AC', 900000, 'Wi-Fi|Kasur|Lemari');

    final b1 = await kamar(ruang, 'B1', 'AC', 1650000, full);
    final b2 = await kamar(ruang, 'B2', 'AC', 1800000, 'AC|Wi-Fi|KM dalam|Kasur|Lemari');
    final b3 = await kamar(ruang, 'B3', 'AC', 1700000, 'AC|Wi-Fi|KM dalam|Kasur|Lemari|Meja belajar');
    final b4 = await kamar(ruang, 'B4', 'Non-AC', 1550000, 'Wi-Fi|KM dalam|Parkir motor|Kasur');
    await kamar(ruang, 'B5', 'AC', 1750000, full);

    await kamar(sela, 'C1', 'AC', 1350000, full);
    await kamar(sela, 'C2', 'Non-AC', 1150000, 'Wi-Fi|KM dalam|Parkir motor|Kasur|Lemari');
    final c3 = await kamar(sela, 'C3', 'AC', 1250000, 'AC|Wi-Fi|Parkir motor|Kasur');
    final c4 = await kamar(sela, 'C4', 'Non-AC', 1200000, 'Wi-Fi|KM dalam|Kasur|Lemari');

    await kamar(lumbung, 'D1', 'Non-AC', 950000, 'Wi-Fi|Kasur|Lemari');
    final d2 = await kamar(lumbung, 'D2', 'Non-AC', 1000000, 'Wi-Fi|KM dalam|Kasur');
    await kamar(lumbung, 'D3', 'Non-AC', 900000, 'Wi-Fi|Kasur');
    final d4 = await kamar(lumbung, 'D4', 'AC', 1050000, 'AC|Wi-Fi|KM dalam|Kasur|Lemari');

    await kamar(pesisir, 'E1', 'Non-AC', 800000, 'Wi-Fi|Parkir motor|Kasur');
    await kamar(pesisir, 'E2', 'Non-AC', 850000, 'Wi-Fi|KM dalam|Kasur');
    final e3 = await kamar(pesisir, 'E3', 'AC', 900000, 'AC|Wi-Fi|Kasur|Lemari');

    // ---------------------------------------------------------- Penghuni
    Future<int> penghuni(int kamarId, String nama, String hp, String asal, String masuk,
            {int? userId, String? keluar}) =>
        db.insert('penghuni', {
          'kamar_id': kamarId,
          'user_id': userId,
          'nama': nama,
          'no_hp': hp,
          'asal': asal,
          'tanggal_masuk': masuk,
          'tanggal_keluar': keluar,
        });

    // Riwayat: sudah keluar (kamar tetap tercatat, pembayaran lama tetap tampil).
    final bima = await penghuni(a2, 'Bima Pratama', '081200000002', 'Tabanan', monthStart(-6),
        keluar: Clock.dayOffset(monthStart(-3), -1));
    final citra = await penghuni(b1, 'Citra Maharani', '081200000012', 'Karangasem', monthStart(-5),
        keluar: Clock.dayOffset(monthStart(-2), -1));

    // Aktif.
    final komang = await penghuni(a2, 'Komang Adi', '081200000003', 'Klungkung', monthStart(-3));
    final gedeP = await penghuni(a4, 'Gede Wirawan', '081200000004', 'Bangli', monthStart(-4), userId: gede);
    final alyaP = await penghuni(a5, 'Alya Putri', '081200000001', 'Singaraja', monthStart(-1), userId: alya);
    final sari = await penghuni(b2, 'Sari Wulandari', '081200000005', 'Jembrana', monthStart(-3));
    final putu = await penghuni(b4, 'Putu Ayu', '081200000006', 'Gianyar', monthStart(-2));
    final wayan = await penghuni(c3, 'Wayan Sudarma', '081200000007', 'Karangasem', monthStart(-4));
    final ketut = await penghuni(c4, 'Ketut Arya', '081200000008', 'Bangli', monthStart(-2));
    final luh = await penghuni(d2, 'Luh Sekar', '081200000009', 'Tabanan', monthStart(-3));
    final novi = await penghuni(d4, 'Novi Anggraini', '081200000010', 'Denpasar', monthStart(-1));
    final dewa = await penghuni(e3, 'Dewa Made', '081200000011', 'Buleleng', monthStart(-2));

    // -------------------------------------------------------- Pembayaran
    Future<void> pay(int penghuniId, String nomor, int amount, List<int> offsets, {int day = 3}) async {
      for (final offset in offsets) {
        await db.insert('pembayaran', {
          'penghuni_id': penghuniId,
          'bulan': Clock.monthOffset(month, offset),
          'jumlah': amount,
          'tanggal_bayar': payDate(offset, day),
          'nomor_kamar_snapshot': nomor,
        });
      }
    }

    await pay(bima, 'A2', 1400000, [-6, -5, -4]);
    await pay(citra, 'B1', 1650000, [-5, -4, -3]);
    await pay(komang, 'A2', 1400000, [-3, -2, -1]); // belum bayar bulan ini
    await pay(gedeP, 'A4', 1100000, [-2, -1, 0], day: 2);
    await pay(alyaP, 'A5', 900000, [-1]); // belum bayar bulan ini
    await pay(sari, 'B2', 1800000, [-2, -1, 0], day: 1);
    await pay(putu, 'B4', 1550000, [-2, -1]); // belum bayar bulan ini
    await pay(wayan, 'C3', 1250000, [-2, -1, 0]);
    await pay(ketut, 'C4', 1200000, [-1, 0], day: 1);
    await pay(luh, 'D2', 1000000, [-2, -1, 0], day: 2);
    await pay(novi, 'D4', 1050000, [-1]); // belum bayar bulan ini
    await pay(dewa, 'E3', 900000, [-1, 0], day: 1);

    // ------------------------------------------------------------ Barang
    Future<void> barang(int penghuniId, String nama, String kategori, int jumlah, String kondisi, int ago) =>
        db.insert('barang', {
          'penghuni_id': penghuniId,
          'nama': nama,
          'kategori': kategori,
          'jumlah': jumlah,
          'kondisi': kondisi,
          'tanggal_beli': daysAgo(ago),
        });

    await barang(alyaP, 'Laptop', 'Elektronik', 1, 'Baik', 470);
    await barang(alyaP, 'Charger', 'Elektronik', 2, 'Rusak', 450);
    await barang(alyaP, 'Headphone', 'Elektronik', 1, 'Baik', 317);
    await barang(alyaP, 'Kemeja', 'Pakaian', 5, 'Baik', 290);
    await barang(alyaP, 'Jaket & hoodie', 'Pakaian', 2, 'Baik', 372);
    await barang(alyaP, 'Celana', 'Pakaian', 3, 'Baik', 236);
    await barang(alyaP, 'Piring', 'Alat Makan', 3, 'Baik', 43);
    await barang(alyaP, 'Gelas', 'Alat Makan', 2, 'Baik', 43);
    await barang(alyaP, 'Sendok', 'Alat Makan', 4, 'Baik', 43);
    await barang(alyaP, 'Sepatu', 'Lainnya', 1, 'Baik', 199);
    await barang(alyaP, 'Tas', 'Lainnya', 2, 'Baik', 141);
    await barang(alyaP, 'Payung', 'Lainnya', 1, 'Rusak', 66);
    // Barang penghuni lain: untuk menguji isolasi antar penghuni (BRG-6).
    await barang(gedeP, 'Tablet', 'Elektronik', 1, 'Baik', 118);
    await barang(gedeP, 'Rice cooker', 'Alat Makan', 1, 'Baik', 90);

    // ------------------------------------------------------------ Ulasan
    Future<void> ulasan(int userId, int kosId, int rating, String komentar, int ago) => db.insert('ulasan', {
          'user_id': userId,
          'kos_id': kosId,
          'rating': rating,
          'komentar': komentar,
          'dibuat_pada': daysAgo(ago),
        });

    await ulasan(nadia, teduh, 5, 'Kamarnya terang dan meja belajarnya nyaman. Kebutuhan harian juga mudah dijangkau.', 6);
    await ulasan(dimas, teduh, 4, 'Lingkungannya tenang. Sebaiknya cek pilihan kamar saat survei karena fasilitasnya berbeda.', 9);
    await ulasan(ayu, teduh, 5, 'Suka suasana kamarnya yang rapi. Pengelola membantu menjelaskan rincian biaya.', 15);
    await ulasan(rizky, teduh, 4, 'Pilihan yang nyaman untuk kuliah. Tempat makan dan laundry dekat.', 19);
    await ulasan(nadia, ruang, 5, 'Kamar terasa nyaman dan pencahayaan alaminya bagus.', 5);
    await ulasan(sinta, ruang, 5, 'Meja dan penyimpanannya membantu kamar tetap rapi.', 8);
    await ulasan(ayu, ruang, 4, 'Fasilitas sesuai kebutuhan. Tanyakan biaya listrik sebelum memutuskan.', 12);
    await ulasan(dimas, ruang, 5, 'Suasananya tenang untuk istirahat setelah kerja.', 16);
    await ulasan(rizky, ruang, 5, 'Suka warna kamar yang netral dan akses kebutuhan harian di sekitar.', 22);
    await ulasan(nadia, lumbung, 4, 'Kamar bersih dan tenang, dekat pusat kota Tabanan.', 11);
    await ulasan(dimas, lumbung, 3, 'Cukup nyaman. Parkir agak sempit saat sore hari.', 25);
    await ulasan(ayu, pesisir, 4, 'Dekat pantai dan suasananya santai. Cocok untuk yang suka tenang.', 4);

    // ----------------------------------------------------------- Favorit
    await db.insert('favorit', {'user_id': alya, 'kos_id': ruang});
    await db.insert('favorit', {'user_id': alya, 'kos_id': sela});
    await db.insert('favorit', {'user_id': nadia, 'kos_id': teduh});

    // --------------------------------------------------------- Pengajuan
    // Contoh pengajuan sewa lokal: satu menunggu keputusan Rani, satu ditolak.
    await db.insert('pengajuan', {
      'user_id': nadia,
      'kamar_id': a1,
      'nama': 'Nadia Paramita',
      'no_hp': '081300000001',
      'asal': 'Denpasar',
      'rencana_masuk': Clock.dayOffset(today, 7),
      'catatan': 'Ingin survei dulu akhir pekan ini.',
      'status': 'menunggu',
      'dibuat_pada': daysAgo(1),
    });
    await db.insert('pengajuan', {
      'user_id': sinta,
      'kamar_id': b3,
      'nama': 'Sinta Dewi',
      'no_hp': '081300000002',
      'asal': 'Tabanan',
      'rencana_masuk': daysAgo(2),
      'status': 'ditolak',
      'alasan_tolak': 'Kamar sudah dipesan calon penghuni lain secara langsung.',
      'dibuat_pada': daysAgo(9),
      'diputuskan_pada': daysAgo(8),
    });
  }
}
