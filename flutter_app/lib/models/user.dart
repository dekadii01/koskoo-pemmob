/// Role akun. Penghuni bukan role: ia akun `pencari` yang terhubung ke
/// baris `penghuni` melalui `penghuni.user_id`.
class Role {
  Role._();
  static const pencari = 'pencari';
  static const pemilik = 'pemilik';
  static const admin = 'admin';

  static String label(String role) => switch (role) {
        admin => 'Super Admin',
        pemilik => 'Pemilik kos',
        pencari => 'Pencari kos',
        _ => role,
      };
}

/// Status verifikasi pemilik; terpisah dari status aktif akun.
class Verification {
  Verification._();
  static const pending = 'pending';
  static const approved = 'approved';
  static const rejected = 'rejected';

  static String label(String? status) => switch (status) {
        approved => 'Disetujui',
        rejected => 'Ditolak',
        _ => 'Menunggu',
      };
}

class AppUser {
  const AppUser({
    required this.id,
    required this.nama,
    required this.email,
    required this.role,
    required this.statusAktif,
    required this.dibuatPada,
    this.statusVerifikasi,
    this.catatanPenolakan,
    this.diverifikasiPada,
  });

  final int id;
  final String nama;
  final String email;
  final String role;

  /// `aktif` / `nonaktif`
  final String statusAktif;

  /// `pending` / `approved` / `rejected` untuk pemilik, null untuk role lain.
  final String? statusVerifikasi;
  final String? catatanPenolakan;
  final String? diverifikasiPada;
  final String dibuatPada;

  bool get isActive => statusAktif == 'aktif';
  bool get isAdmin => role == Role.admin;
  bool get isPemilik => role == Role.pemilik;
  bool get isPencari => role == Role.pencari;
  bool get isApprovedOwner => isPemilik && statusVerifikasi == Verification.approved;

  bool sameAs(AppUser o) =>
      id == o.id &&
      nama == o.nama &&
      email == o.email &&
      role == o.role &&
      statusAktif == o.statusAktif &&
      statusVerifikasi == o.statusVerifikasi &&
      catatanPenolakan == o.catatanPenolakan &&
      diverifikasiPada == o.diverifikasiPada;

  factory AppUser.fromMap(Map<String, Object?> m) => AppUser(
        id: m['id'] as int,
        nama: m['nama'] as String,
        email: m['email'] as String,
        role: m['role'] as String,
        statusAktif: m['status_aktif'] as String,
        statusVerifikasi: m['status_verifikasi'] as String?,
        catatanPenolakan: m['catatan_penolakan'] as String?,
        diverifikasiPada: m['diverifikasi_pada'] as String?,
        dibuatPada: m['dibuat_pada'] as String,
      );
}

/// Ringkasan user untuk admin (dengan hitungan relasi).
class UserSummary {
  const UserSummary({
    required this.user,
    required this.kosCount,
    required this.linkedActive,
    this.activeResidents = 0,
    this.reservations = 0,
  });
  final AppUser user;
  final int kosCount;
  final bool linkedActive;

  /// Penghuni aktif dan reservasi yang dikonfirmasi pada kos miliknya (pemilik).
  final int activeResidents;
  final int reservations;
}
