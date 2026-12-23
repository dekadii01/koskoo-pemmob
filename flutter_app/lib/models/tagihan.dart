import '../utils/clock.dart';

class Tagihan {
  const Tagihan({required this.id, required this.penghuniId, required this.bulan,
    required this.mulai, required this.selesai, required this.jatuhTempo,
    required this.jumlah, required this.dibayar, required this.nama,
    required this.kosNama, required this.kamarNomor, required this.kosId, this.pembayaranId, this.penghuniKeluar});
  final int id, penghuniId, jumlah, dibayar, kosId;
  final int? pembayaranId;
  final String bulan, mulai, selesai, jatuhTempo, nama, kosNama, kamarNomor;
  final String? penghuniKeluar;

  /// Periode yang baru mulai setelah penghuni keluar tidak lagi ditagih; uang
  /// yang sudah diterima diselesaikan langsung.
  bool get dibatalkan => penghuniKeluar != null && mulai.compareTo(penghuniKeluar!) >= 0;
  int get sisa => !dibatalkan && jumlah > dibayar ? jumlah - dibayar : 0;
  String get status => dibatalkan ? 'Periode dibatalkan' : sisa == 0 ? 'Lunas'
      : jatuhTempo.compareTo(Clock.today()) < 0 ? 'Terlambat'
      : dibayar > 0 ? 'Dibayar sebagian' : 'Belum dibayar';
  factory Tagihan.fromMap(Map<String, Object?> m) => Tagihan(
    id: m['id'] as int, penghuniId: m['penghuni_id'] as int,
    bulan: m['bulan'] as String, mulai: m['mulai'] as String,
    selesai: m['selesai'] as String, jatuhTempo: m['jatuh_tempo'] as String,
    jumlah: m['jumlah'] as int, dibayar: (m['dibayar'] as int?) ?? 0,
    nama: m['nama'] as String, kosNama: m['kos_nama'] as String,
    kamarNomor: m['kamar_nomor'] as String, kosId: m['kos_id'] as int,
    pembayaranId: m['pembayaran_id'] as int?,
    penghuniKeluar: m['penghuni_keluar'] as String?);
}
