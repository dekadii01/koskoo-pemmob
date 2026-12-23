class Ulasan {
  const Ulasan({
    required this.id,
    required this.userId,
    required this.kosId,
    required this.rating,
    required this.komentar,
    required this.dibuatPada,
    this.userNama = '',
    this.kosNama = '',
    this.kosPublik = true,
  });

  final int id;
  final int userId;
  final int kosId;
  final int rating;
  final String komentar;
  final String dibuatPada;
  final String userNama;
  final String kosNama;

  /// Detail kos masih bisa dibuka pencari (pemilik aktif dan terverifikasi).
  final bool kosPublik;

  factory Ulasan.fromMap(Map<String, Object?> m) => Ulasan(
        id: m['id'] as int,
        userId: m['user_id'] as int,
        kosId: m['kos_id'] as int,
        rating: m['rating'] as int,
        komentar: m['komentar'] as String,
        dibuatPada: m['dibuat_pada'] as String,
        userNama: (m['user_nama'] as String?) ?? '',
        kosNama: (m['kos_nama'] as String?) ?? '',
        kosPublik: ((m['kos_publik'] as int?) ?? 1) == 1,
      );
}
