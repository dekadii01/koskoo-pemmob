import '../utils/clock.dart';

class SewaLanjutan {
  const SewaLanjutan({required this.id, required this.penghuniId, required this.jenis,
    required this.status, required this.mulai, required this.dibuatPada,
    required this.nama, required this.kosNama, required this.kamarNomor,
    this.selesai, this.durasi = 0, this.harga = 0, this.catatan, this.alasan,
    this.diputuskanPada, this.keluarAktual, this.tanggalMasuk});

  static const perpanjangan = 'perpanjangan';
  static const keluar = 'keluar';
  static const menunggu = 'menunggu';
  static const disetujui = 'disetujui';
  static const ditolak = 'ditolak';
  static const dibatalkan = 'dibatalkan';
  static const tuntas = 'selesai';

  /// SQL: pengajuan yang belum selesai; padanan [isOpen].
  static const sqlOpen = "(status = 'menunggu' OR (jenis = 'keluar' AND status = 'disetujui'))";

  /// Sama dengan [sqlOpen] untuk query gabungan beralias `sl`; tabel kos juga
  /// memiliki kolom `jenis`.
  static const sqlOpenSl = "(sl.status = 'menunggu' OR (sl.jenis = 'keluar' AND sl.status = 'disetujui'))";

  /// Awal tambahan sewa: akhir kontrak, atau bulan depan bila sewa bulanan.
  static String startAfter(String? akhirSewa) => akhirSewa ?? '${Clock.monthOffset(Clock.currentMonth(), 1)}-01';

  final int id, penghuniId, durasi, harga;
  final String jenis, status, mulai, dibuatPada, nama, kosNama, kamarNomor;
  final String? selesai, catatan, alasan, diputuskanPada, keluarAktual;
  final String? tanggalMasuk;
  bool get isRenewal => jenis == perpanjangan;
  bool get isPending => status == menunggu;
  bool get isOpen => isPending || (!isRenewal && status == disetujui);
  int get total => harga * durasi;
  String get title => isRenewal ? 'Perpanjangan sewa' : 'Pengajuan keluar';
  String get statusLabel => switch (status) {
    disetujui => isRenewal ? 'Disetujui' : 'Menunggu check-out',
    ditolak => 'Ditolak', dibatalkan => 'Dibatalkan',
    tuntas => 'Sudah check-out', _ => 'Menunggu keputusan',
  };

  factory SewaLanjutan.fromMap(Map<String, Object?> m) => SewaLanjutan(
    id: m['id'] as int, penghuniId: m['penghuni_id'] as int,
    jenis: m['jenis'] as String, status: m['status'] as String,
    mulai: m['mulai'] as String, selesai: m['selesai'] as String?,
    durasi: (m['durasi'] as int?) ?? 0, harga: (m['harga'] as int?) ?? 0,
    catatan: m['catatan'] as String?, alasan: m['alasan'] as String?,
    dibuatPada: m['dibuat_pada'] as String,
    diputuskanPada: m['diputuskan_pada'] as String?,
    keluarAktual: m['keluar_aktual'] as String?,
    tanggalMasuk: m['check_in'] as String?,
    nama: m['pemohon_nama'] as String, kosNama: m['kos_nama'] as String,
    kamarNomor: m['kamar_nomor'] as String);
}
