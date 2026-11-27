class Penghuni {
  const Penghuni({
    required this.id,
    required this.kamarId,
    required this.nama,
    required this.noHp,
    required this.asal,
    required this.tanggalMasuk,
    this.userId,
    this.tanggalKeluar,
    this.kamarNomor = '',
    this.kosId = 0,
    this.kosNama = '',
    this.harga = 0,
    this.userNama,
    this.userEmail,
    this.paymentCount = 0,
    this.itemCount = 0,
  });

  final int id;
  final int kamarId;
  final int? userId;
  final String nama;
  final String noHp;
  final String asal;
  final String tanggalMasuk;
  final String? tanggalKeluar;

  // Kolom gabungan (join) untuk tampilan.
  final String kamarNomor;
  final int kosId;
  final String kosNama;
  final int harga;
  final String? userNama;
  final String? userEmail;
  final int paymentCount;
  final int itemCount;

  bool get isActive => tanggalKeluar == null;
  bool get hasHistory => paymentCount > 0 || itemCount > 0;

  factory Penghuni.fromMap(Map<String, Object?> m) => Penghuni(
        id: m['id'] as int,
        kamarId: m['kamar_id'] as int,
        userId: m['user_id'] as int?,
        nama: m['nama'] as String,
        noHp: m['no_hp'] as String,
        asal: m['asal'] as String,
        tanggalMasuk: m['tanggal_masuk'] as String,
        tanggalKeluar: m['tanggal_keluar'] as String?,
        kamarNomor: (m['kamar_nomor'] as String?) ?? '',
        kosId: (m['kos_id'] as int?) ?? 0,
        kosNama: (m['kos_nama'] as String?) ?? '',
        harga: (m['harga'] as int?) ?? 0,
        userNama: m['user_nama'] as String?,
        userEmail: m['user_email'] as String?,
        paymentCount: (m['payment_count'] as int?) ?? 0,
        itemCount: (m['item_count'] as int?) ?? 0,
      );
}

/// Relasi aktif akun pencari → penghuni, untuk Kos Saya.
class Tenancy {
  const Tenancy({required this.penghuni, required this.kosId, required this.kamarId});
  final Penghuni penghuni;
  final int kosId;
  final int kamarId;
}
