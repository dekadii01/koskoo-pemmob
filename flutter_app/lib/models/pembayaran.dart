class Pembayaran {
  const Pembayaran({
    required this.id,
    required this.penghuniId,
    required this.bulan,
    required this.jumlah,
    required this.tanggalBayar,
    required this.nomorKamarSnapshot,
    this.penghuniNama = '',
    this.kosId = 0,
    this.kosNama = '',
    this.penghuniKeluar = false,
  });

  final int id;
  final int penghuniId;

  /// Periode sewa `YYYY-MM`, terpisah dari tanggal bayar.
  final String bulan;
  final int jumlah;
  final String tanggalBayar;

  /// Label kamar saat pembayaran dicatat (riwayat tetap utuh).
  final String nomorKamarSnapshot;
  final String penghuniNama;
  final int kosId;
  final String kosNama;
  final bool penghuniKeluar;

  factory Pembayaran.fromMap(Map<String, Object?> m) => Pembayaran(
        id: m['id'] as int,
        penghuniId: m['penghuni_id'] as int,
        bulan: m['bulan'] as String,
        jumlah: m['jumlah'] as int,
        tanggalBayar: m['tanggal_bayar'] as String,
        nomorKamarSnapshot: m['nomor_kamar_snapshot'] as String,
        penghuniNama: (m['penghuni_nama'] as String?) ?? '',
        kosId: (m['kos_id'] as int?) ?? 0,
        kosNama: (m['kos_nama'] as String?) ?? '',
        penghuniKeluar: m['penghuni_keluar'] != null,
      );
}

/// Ringkasan dashboard pemilik (DSB-1..3).
class OwnerDashboard {
  const OwnerDashboard({
    required this.month,
    required this.totalRooms,
    required this.occupiedRooms,
    required this.activeResidents,
    required this.unpaidCount,
    required this.unpaidTotal,
    required this.paidTotal,
    required this.kosCount,
    this.reservedRooms = 0,
    this.overdueCount = 0,
    this.overdueTotal = 0,
  });
  final String month;
  final int totalRooms;
  final int occupiedRooms;
  final int activeResidents;
  final int unpaidCount;
  final int unpaidTotal;
  final int paidTotal;
  final int kosCount;
  final int reservedRooms;

  /// Tagihan belum lunas dari bulan-bulan sebelum [month].
  final int overdueCount;
  final int overdueTotal;
  int get emptyRooms => totalRooms - occupiedRooms - reservedRooms;
}
