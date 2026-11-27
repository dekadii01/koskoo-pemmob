import 'package:intl/intl.dart';

import 'clock.dart';

/// Format tampilan berbahasa Indonesia: Rupiah, tanggal `dd MMM yyyy`, bulan.
class Fmt {
  Fmt._();

  static final NumberFormat _number = NumberFormat.decimalPattern('id_ID');

  /// `Rp 1.500.000`
  static String rupiah(int value) => 'Rp ${_number.format(value)}';

  /// Angka bulat dua digit seperti statistik HTML (`04`).
  static String twoDigits(int value) => value.toString().padLeft(2, '0');

  /// `27 Nov 2026`
  static String date(String? value) {
    final d = Clock.parseDate(value);
    if (d == null) return value ?? '-';
    return DateFormat('dd MMM yyyy', 'id_ID').format(d);
  }

  /// `November 2026` dari `2026-11`.
  static String month(String value) {
    final parts = value.split('-');
    if (parts.length != 2) return value;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (y == null || m == null || m < 1 || m > 12) return value;
    return DateFormat('MMMM yyyy', 'id_ID').format(DateTime.utc(y, m, 1));
  }

  /// Rating dengan satu angka desimal dan koma (`4,5`).
  static String rating(double value) =>
      NumberFormat('0.0', 'id_ID').format(value);

  /// Rating maksimal satu desimal tanpa nol berlebih (`4,5` atau `5`).
  static String ratingShort(double value) =>
      NumberFormat('0.#', 'id_ID').format(value);

  /// Inisial maksimal dua huruf dari nama.
  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2);
    final text = parts.map((p) => String.fromCharCode(p.runes.first).toUpperCase()).join();
    return text.isEmpty ? '?' : text;
  }
}
