/// Waktu aplikasi mengikuti Asia/Makassar (WITA, UTC+8, tanpa DST).
///
/// Semua tanggal disimpan sebagai teks `YYYY-MM-DD` dan periode sewa sebagai
/// `YYYY-MM`, sehingga perbandingan string sama dengan perbandingan tanggal.
class Clock {
  Clock._();

  /// Dapat diganti pada pengujian agar "hari ini" stabil.
  static DateTime Function() nowProvider = () => DateTime.now().toUtc();

  /// Tanggal & jam saat ini dalam zona WITA (dikembalikan sebagai DateTime UTC
  /// yang komponennya sudah bergeser +8 jam).
  static DateTime nowWita() => nowProvider().toUtc().add(const Duration(hours: 8));

  /// Hari ini (WITA) dalam format `YYYY-MM-DD`.
  static String today() => dateKey(nowWita());

  /// Bulan berjalan (WITA) dalam format `YYYY-MM`.
  static String currentMonth() => today().substring(0, 7);

  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Menggeser periode `YYYY-MM` sebanyak [offset] bulan.
  static String monthOffset(String month, int offset) {
    final parts = month.split('-');
    final year = int.parse(parts[0]);
    final m = int.parse(parts[1]);
    final d = DateTime.utc(year, m + offset, 1);
    return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
  }

  /// Menggeser tanggal `YYYY-MM-DD` sebanyak [days] hari.
  static String dayOffset(String date, int days) {
    final d = parseDate(date)!.add(Duration(days: days));
    return dateKey(d);
  }

  /// Ulang bulan dari tanggal asal; 31 Januari + 1 bulan menjadi akhir Februari.
  /// Akhir periode bersifat eksklusif (tanggal check-out).
  static String addMonths(String date, int months) {
    final start = parseDate(date)!;
    final target = DateTime.utc(start.year, start.month + months, 1);
    final last = DateTime.utc(target.year, target.month + 1, 0).day;
    return dateKey(DateTime.utc(target.year, target.month, start.day > last ? last : start.day));
  }

  /// Parsing ketat `YYYY-MM-DD`; null jika format atau tanggal tidak valid.
  static DateTime? parseDate(String? value) {
    if (value == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) return null;
    final parts = value.split('-').map(int.parse).toList();
    final d = DateTime.utc(parts[0], parts[1], parts[2]);
    if (d.year != parts[0] || d.month != parts[1] || d.day != parts[2]) return null;
    return d;
  }
}
