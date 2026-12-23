import '../utils/formatters.dart';

/// Biaya dasar bulanan, deposit sekali, dan aturan utilitas; tanpa transfer otomatis.
class BiayaSewa {
  const BiayaSewa({this.deposit = 0, this.listrik = 'konfirmasi', this.air = 'konfirmasi'});
  final int deposit;
  final String listrik, air;
  static const options = ['termasuk', 'terpisah', 'konfirmasi'];
  static String label(String value) => switch (value) {
    'termasuk' => 'Termasuk sewa', 'terpisah' => 'Ditagih terpisah', _ => 'Konfirmasi ke pemilik',
  };
  String summary(int monthly, int months) =>
    'Sewa $months bulan: ${Fmt.rupiah(monthly * months)}\n'
    'Deposit sekali: ${Fmt.rupiah(deposit)}\n'
    'Total dasar + deposit: ${Fmt.rupiah(monthly * months + deposit)}\n'
    'Listrik: ${label(listrik)}\nAir: ${label(air)}\n'
    'Utilitas terpisah mengikuti pemakaian/kesepakatan dan belum masuk total. '
    'Deposit dicatat dan dikembalikan manual oleh pemilik.';
  factory BiayaSewa.fromMap(Map<String, Object?> m) => BiayaSewa(
    deposit: (m['deposit'] as int?) ?? 0,
    listrik: (m['listrik'] as String?) ?? 'konfirmasi', air: (m['air'] as String?) ?? 'konfirmasi');
}
