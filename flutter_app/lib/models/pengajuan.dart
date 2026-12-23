import '../utils/clock.dart';
import 'biaya_sewa.dart';

/// Status pengajuan sewa lokal.
class PengajuanStatus {
  PengajuanStatus._();
  static const menunggu = 'menunggu';
  static const diterima = 'diterima';
  static const checkIn = 'check_in';
  static const tidakDatang = 'tidak_datang';
  static const ditolak = 'ditolak';
  static const dibatalkan = 'dibatalkan';

  static const all = [menunggu, diterima, checkIn, ditolak, dibatalkan, tidakDatang];

  static String label(String status) => switch (status) {
        diterima => 'Reservasi dikonfirmasi',
        checkIn => 'Sudah check-in',
        tidakDatang => 'Tidak datang',
        ditolak => 'Ditolak',
        dibatalkan => 'Dibatalkan',
        _ => 'Menunggu',
      };
}

/// Pengajuan dan reservasi sebelum check-in. Penghuni baru dibuat saat
/// kedatangan dikonfirmasi, terpisah dari persetujuan reservasi.
class Pengajuan {
  const Pengajuan({
    required this.id,
    required this.userId,
    required this.kamarId,
    required this.nama,
    required this.noHp,
    required this.asal,
    required this.rencanaMasuk,
    required this.status,
    required this.dibuatPada,
    this.durasiBulan = 1,
    this.akhirSewa,
    this.catatan,
    this.alasanTolak,
    this.penghuniId,
    this.diputuskanPada,
    this.kosId = 0,
    this.kosNama = '',
    this.kamarNomor = '',
    this.harga = 0,
    this.userEmail = '',
    this.kamarTerisi = false,
    this.biaya = const BiayaSewa(),
    this.alasanBatal,
  });

  final int id;
  final int userId;
  final int kamarId;
  final String nama;
  final String noHp;
  final String asal;
  final String rencanaMasuk;
  final int durasiBulan;
  final String? akhirSewa;
  final String? catatan;
  final String status;
  final String? alasanTolak;
  final int? penghuniId;
  final String dibuatPada;
  final String? diputuskanPada;

  // Kolom gabungan untuk tampilan.
  final int kosId;
  final String kosNama;
  final String kamarNomor;
  final int harga;
  final String userEmail;

  /// Kamar sudah ditempati penghuni aktif (pengajuan tidak bisa diterima).
  final bool kamarTerisi;
  final BiayaSewa biaya;
  final String? alasanBatal;

  bool get isReserved => status == PengajuanStatus.diterima;
  bool get isOpen => isPending || isReserved;
  bool get isPending => status == PengajuanStatus.menunggu;

  /// Menunggu keputusan, tetapi tanggal mulainya sudah lewat: tidak bisa
  /// diterima lagi, hanya ditolak atau dibatalkan.
  bool get startPassed => isPending && rencanaMasuk.compareTo(Clock.today()) < 0;

  /// Reservasi yang seluruh periodenya sudah lewat tanpa check-in.
  bool get periodPassed => isReserved && akhirSewa != null && akhirSewa!.compareTo(Clock.today()) <= 0;

  factory Pengajuan.fromMap(Map<String, Object?> m) => Pengajuan(
        id: m['id'] as int,
        userId: m['user_id'] as int,
        kamarId: m['kamar_id'] as int,
        nama: m['nama'] as String,
        noHp: m['no_hp'] as String,
        asal: m['asal'] as String,
        rencanaMasuk: m['rencana_masuk'] as String,
        catatan: m['catatan'] as String?,
        status: m['tidak_datang'] == 1 ? PengajuanStatus.tidakDatang : m['status'] == 'diterima' && m['penghuni_id'] != null
            ? PengajuanStatus.checkIn : m['status'] as String,
        durasiBulan: (m['durasi_bulan'] as int?) ?? 1,
        akhirSewa: m['akhir_sewa'] as String?,
        alasanTolak: m['alasan_tolak'] as String?,
        penghuniId: m['penghuni_id'] as int?,
        dibuatPada: m['dibuat_pada'] as String,
        diputuskanPada: m['diputuskan_pada'] as String?,
        kosId: (m['kos_id'] as int?) ?? 0,
        kosNama: (m['kos_nama'] as String?) ?? '',
        kamarNomor: (m['kamar_nomor'] as String?) ?? '',
        harga: (m['harga'] as int?) ?? 0,
        userEmail: (m['user_email'] as String?) ?? '',
        kamarTerisi: ((m['kamar_terisi'] as int?) ?? 0) == 1,
        biaya: BiayaSewa.fromMap(m), alasanBatal: m['alasan_batal'] as String?,
      );
}
