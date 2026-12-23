import 'kamar.dart';

class Kos {
  const Kos({
    required this.id,
    required this.ownerId,
    required this.nama,
    required this.alamat,
    required this.kota,
    required this.jenis,
    required this.noWa,
    required this.latitude,
    required this.longitude,
    this.fotoPath,
    this.deskripsi,
    this.luasKamar,
  });

  final int id;
  final int ownerId;
  final String nama;
  final String alamat;
  final String kota;

  /// Putra / Putri / Campur
  final String jenis;
  final String noWa;

  /// `asset:<kunci>` untuk foto seed, nama file untuk foto unggahan, null
  /// untuk placeholder.
  final String? fotoPath;
  final double latitude;
  final double longitude;
  final String? deskripsi;
  final int? luasKamar;

  /// Nama area dari alamat (`Jl. X, Renon, Denpasar` → `Renon`).
  String? get areaLabel {
    final parts = alamat.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2 && parts.last.toLowerCase() == kota.toLowerCase()) {
      final area = parts[parts.length - 2];
      if (!area.toLowerCase().startsWith('jl')) return area;
    }
    return null;
  }

  /// `Renon, Denpasar` atau `Denpasar, Bali`.
  String get locationLabel => areaLabel != null ? '$areaLabel, $kota' : '$kota, Bali';

  /// Judul dua baris untuk kartu stack dan hero detail.
  String get cardTitle => '$nama\n${areaLabel ?? kota}';

  String get description =>
      (deskripsi == null || deskripsi!.trim().isEmpty) ? 'Informasi kamar akan ditambahkan oleh pengelola.' : deskripsi!.trim();

  factory Kos.fromMap(Map<String, Object?> m) => Kos(
        id: m['id'] as int,
        ownerId: m['owner_id'] as int,
        nama: m['nama'] as String,
        alamat: m['alamat'] as String,
        kota: m['kota'] as String,
        jenis: m['jenis'] as String,
        noWa: m['no_wa'] as String,
        fotoPath: m['foto_path'] as String?,
        latitude: (m['latitude'] as num).toDouble(),
        longitude: (m['longitude'] as num).toDouble(),
        deskripsi: m['deskripsi'] as String?,
        luasKamar: m['luas_kamar'] as int?,
      );
}

/// Kos untuk tampilan publik/pencari: kamar kosong, rating terhitung.
class KosListing {
  const KosListing({
    required this.kos,
    required this.ownerNama,
    required this.emptyRooms,
    required this.totalRooms,
    required this.reviewCount,
    this.ratingAvg,
    required this.isPublic,
  });

  final Kos kos;
  final String ownerNama;
  final List<Kamar> emptyRooms;
  final int totalRooms;
  final double? ratingAvg;
  final int reviewCount;

  /// Pemilik aktif dan terverifikasi (detail boleh dibuka publik).
  final bool isPublic;

  bool get hasEmptyRoom => emptyRooms.isNotEmpty;

  /// Kos tampil di pencarian: pemilik aktif, terverifikasi, ada kamar kosong.
  bool get isSearchable => isPublic && hasEmptyRoom;

  int? get minPrice => emptyRooms.isEmpty
      ? null
      : emptyRooms.map((r) => r.harga).reduce((a, b) => a < b ? a : b);

  /// Kamar kosong yang cocok dengan filter (harga & fasilitas pada kamar yang sama).
  List<Kamar> matchingRooms({int? min, int? max, List<String> facilities = const []}) => emptyRooms
      .where((r) =>
          (min == null || r.harga >= min) &&
          (max == null || r.harga <= max) &&
          facilities.every(r.fasilitas.contains))
      .toList();

  Set<String> get allFacilities => {for (final r in emptyRooms) ...r.fasilitas};
}

/// Kos milik pemilik dengan statistik kamar.
class OwnedKos {
  const OwnedKos({required this.kos, required this.totalRooms, required this.occupiedRooms, this.reservedRooms = 0});
  final Kos kos;
  final int totalRooms;
  final int occupiedRooms;
  final int reservedRooms;
  int get emptyRooms => totalRooms - occupiedRooms - reservedRooms;
}

/// Kos untuk Super Admin.
class AdminKos {
  const AdminKos({
    required this.kos,
    required this.owner,
    required this.ownerActive,
    required this.ownerVerification,
    required this.totalRooms,
    required this.emptyRooms,
    required this.reviewCount,
    this.ratingAvg,
  });
  final Kos kos;
  final String owner;
  final bool ownerActive;
  final String? ownerVerification;
  final int totalRooms;
  final int emptyRooms;
  final int reviewCount;
  final double? ratingAvg;

  bool get visible => ownerActive && ownerVerification == 'approved' && emptyRooms > 0;

  String get visibilityReason {
    if (visible) return 'Tampil di pencarian';
    if (!ownerActive) return 'Akun pemilik nonaktif';
    if (ownerVerification != 'approved') return 'Verifikasi pemilik belum disetujui';
    return 'Belum ada kamar kosong hari ini';
  }
}
