import 'clock.dart';

/// Daftar nilai tetap yang dipakai form dan lapisan data.
class Ref {
  Ref._();

  static const baliRegions = [
    'Denpasar',
    'Badung',
    'Gianyar',
    'Tabanan',
    'Buleleng',
    'Jembrana',
    'Klungkung',
    'Bangli',
    'Karangasem',
  ];
  static const kosTypes = ['Putra', 'Putri', 'Campur'];

  /// Fasilitas filter pencarian (sesuai HTML).
  static const searchFacilities = ['AC', 'Wi-Fi', 'KM dalam', 'Parkir motor'];

  /// Fasilitas form kamar (sesuai HTML pemilik).
  static const roomFacilities = [
    'AC',
    'Wi-Fi',
    'KM dalam',
    'Parkir motor',
    'Kasur',
    'Lemari',
    'Meja belajar',
  ];
  static const itemCategories = ['Elektronik', 'Pakaian', 'Alat Makan', 'Lainnya'];
  static const itemConditions = ['Baik', 'Rusak'];

  static const maxRupiah = 1000000000;
  static const maxItems = 100000;

  // Batas wilayah Bali untuk titik lokasi (KOS-5).
  static const latMin = -9.0;
  static const latMax = -8.0;
  static const lngMin = 114.4;
  static const lngMax = 115.8;
}

/// Validator bersama. Mengembalikan pesan error berbahasa Indonesia atau null.
/// Fungsi yang sama dipanggil ulang di DAO sebagai pengaman kedua.
class V {
  V._();

  static final _emailRe = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static String normalizeEmail(String value) => value.trim().toLowerCase();

  /// Menghapus spasi, tanda hubung, titik, kurung, dan `+` dari nomor telepon.
  static String normalizePhone(String value) => value.replaceAll(RegExp(r'[\s().+-]'), '');

  static String normalizeRoomNumber(String value) => value.trim().toLowerCase();

  static String? requiredText(String? value, String label, {int max = 80, int min = 1}) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return '$label wajib diisi.';
    if (text.length < min) return '$label minimal $min karakter.';
    if (text.length > max) return '$label maksimal $max karakter.';
    return null;
  }

  static String? name(String? value) => requiredText(value, 'Nama', max: 80);

  static String? email(String? value) {
    final text = normalizeEmail(value ?? '');
    if (text.isEmpty) return 'Email wajib diisi.';
    if (text.length > 120 || !_emailRe.hasMatch(text)) return 'Masukkan email yang valid.';
    return null;
  }

  static String? password(String? value) {
    final text = value ?? '';
    if (text.isEmpty) return 'Password wajib diisi.';
    if (text.length < 6) return 'Password minimal 6 karakter.';
    if (text.length > 64) return 'Password maksimal 64 karakter.';
    return null;
  }

  /// Nomor HP/WhatsApp Indonesia: angka dan pemisah umum, 10–14 digit.
  static String? phone(String? value, {String label = 'Nomor HP'}) {
    final raw = (value ?? '').trim();
    if (raw.isEmpty) return '$label wajib diisi.';
    if (!RegExp(r'^\+?[\d\s().-]+$').hasMatch(raw)) return 'Isi $label yang valid, 10–14 digit.';
    final digits = normalizePhone(raw);
    if (!RegExp(r'^\d{10,14}$').hasMatch(digits)) return 'Isi $label yang valid, 10–14 digit.';
    if (!RegExp(r'^(0|62|620)?8').hasMatch(digits)) return 'Awali $label dengan 08 atau 62.';
    return null;
  }

  /// Rupiah bulat > 0 dan ≤ Rp 1.000.000.000.
  static String? rupiah(String? value, {String label = 'nominal'}) {
    final raw = (value ?? '').trim();
    final parsed = int.tryParse(raw);
    if (raw.isEmpty || !RegExp(r'^\d+$').hasMatch(raw) || parsed == null || parsed <= 0 || parsed > Ref.maxRupiah) {
      return 'Isi $label bulat lebih dari Rp 0, maksimal Rp 1.000.000.000.';
    }
    return null;
  }

  static bool validRupiah(int value) => value > 0 && value <= Ref.maxRupiah;

  /// Jumlah barang: bilangan bulat 1 sampai [Ref.maxItems].
  static String? quantity(String? value) {
    final raw = (value ?? '').trim();
    final parsed = int.tryParse(raw);
    if (raw.isEmpty || !RegExp(r'^\d+$').hasMatch(raw) || parsed == null || parsed < 1) {
      return 'Jumlah harus berupa angka bulat minimal 1.';
    }
    if (parsed > Ref.maxItems) return 'Jumlah maksimal 100.000 unit.';
    return null;
  }

  /// Tanggal valid `YYYY-MM-DD`, tidak di masa depan (WITA).
  static String? pastOrToday(String? value, {String label = 'Tanggal'}) {
    if (value == null || value.isEmpty) return '$label wajib diisi.';
    if (Clock.parseDate(value) == null) return 'Masukkan $label yang valid.';
    if (value.compareTo(Clock.today()) > 0) return '$label tidak boleh di masa depan.';
    return null;
  }

  /// Periode sewa `YYYY-MM` antara 2000-01 dan 2100-12.
  static String? month(String? value) {
    if (value == null || !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(value)) {
      return 'Pilih bulan sewa yang valid.';
    }
    if (value.compareTo('2000-01') < 0 || value.compareTo('2100-12') > 0) {
      return 'Pilih bulan yang valid antara tahun 2000 dan 2100.';
    }
    return null;
  }

  static bool validPoint(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite &&
      lat >= Ref.latMin &&
      lat <= Ref.latMax &&
      lng >= Ref.lngMin &&
      lng <= Ref.lngMax;

  static String? point(double? lat, double? lng) => validPoint(lat, lng)
      ? null
      : 'Pilih titik dalam wilayah Bali (latitude −9 s.d. −8, longitude 114.4 s.d. 115.8).';

  static String? region(String? value) =>
      Ref.baliRegions.contains(value) ? null : 'Pilih kabupaten atau kota di Bali.';

  static String? kosType(String? value) => Ref.kosTypes.contains(value) ? null : 'Pilih tipe kos.';

  static String? reviewComment(String? value) {
    // Hitungan karakter disamakan dengan length() pada CHECK SQLite.
    final length = (value ?? '').trim().runes.length;
    if (length < 5) return 'Tulis komentar minimal 5 karakter.';
    if (length > 600) return 'Komentar maksimal 600 karakter.';
    return null;
  }

  static String? rating(int? value) =>
      value == null || value < 1 || value > 5 ? 'Pilih 1–5 bintang.' : null;
}
