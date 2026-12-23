class Penghuni {
  const Penghuni({
    required this.id,
    required this.kamarId,
    required this.nama,
    required this.noHp,
    required this.asal,
    required this.tanggalMasuk,
    this.akhirSewa,
    this.userId,
    this.tanggalKeluar,
    this.kamarNomor = '',
    this.kosId = 0,
    this.kosNama = '',
    this.harga = 0,
    this.sisaTagihan = 0,
    this.userNama,
    this.userEmail,
    this.userActive = true,
    this.paymentCount = 0,
    this.itemCount = 0,
    this.billCount = 0,
    this.changeCount = 0,
    this.depositDiterima = 0,
    this.fromRequest = false,
  });

  final int id;
  final int kamarId;
  final int? userId;
  final String nama;
  final String noHp;
  final String asal;
  final String tanggalMasuk;
  final String? tanggalKeluar;
  final String? akhirSewa;

  // Kolom gabungan (join) untuk tampilan.
  final String kamarNomor;
  final int kosId;
  final String kosNama;
  final int harga;

  /// Sisa tagihan bulan berjalan; hanya diisi oleh daftar Belum Bayar.
  final int sisaTagihan;
  final String? userNama;
  final String? userEmail;

  /// False bila akun terhubung dinonaktifkan admin.
  final bool userActive;
  final int paymentCount;
  final int itemCount;
  final int billCount;

  /// Jumlah pengajuan perpanjangan/keluar.
  final int changeCount;
  final int depositDiterima;

  /// Hunian dibuat dari pengajuan sewa pencari (check-in), bukan dicatat manual.
  final bool fromRequest;

  bool get isActive => tanggalKeluar == null;

  /// Riwayat yang membuat data penghuni tidak boleh dihapus.
  List<String> get deleteBlockers => [
        if (paymentCount > 0) '$paymentCount catatan pembayaran',
        if (itemCount > 0) '$itemCount barang',
        if (depositDiterima > 0) 'catatan deposit',
        if (changeCount > 0) 'riwayat perpanjangan atau keluar',
        if (fromRequest || akhirSewa != null) 'kontrak dari pengajuan sewa',
      ];

  /// Pencari boleh melepas sendiri tautan yang bukan berasal dari pengajuannya.
  bool get canUnlink => isActive && !fromRequest && akhirSewa == null;

  factory Penghuni.fromMap(Map<String, Object?> m) => Penghuni(
        id: m['id'] as int,
        kamarId: m['kamar_id'] as int,
        userId: m['user_id'] as int?,
        nama: m['nama'] as String,
        noHp: m['no_hp'] as String,
        asal: m['asal'] as String,
        tanggalMasuk: m['tanggal_masuk'] as String,
        tanggalKeluar: m['tanggal_keluar'] as String?,
        akhirSewa: m['akhir_sewa'] as String?,
        kamarNomor: (m['kamar_nomor'] as String?) ?? '',
        kosId: (m['kos_id'] as int?) ?? 0,
        kosNama: (m['kos_nama'] as String?) ?? '',
        harga: (m['harga'] as int?) ?? 0,
        sisaTagihan: (m['sisa_tagihan'] as int?) ?? 0,
        userNama: m['user_nama'] as String?,
        userEmail: m['user_email'] as String?,
        userActive: m['user_status'] != 'nonaktif',
        paymentCount: (m['payment_count'] as int?) ?? 0,
        itemCount: (m['item_count'] as int?) ?? 0,
        billCount: (m['bill_count'] as int?) ?? 0,
        changeCount: (m['change_count'] as int?) ?? 0,
        depositDiterima: (m['deposit_diterima'] as int?) ?? 0,
        fromRequest: ((m['from_request'] as int?) ?? 0) == 1,
      );
}
