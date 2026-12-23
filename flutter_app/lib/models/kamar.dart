import 'biaya_sewa.dart';

class Kamar {
  const Kamar({
    required this.id,
    required this.kosId,
    required this.nomor,
    required this.tipe,
    required this.harga,
    required this.fasilitas,
    this.kosNama = '',
    this.activePenghuniId,
    this.activePenghuniNama,
    this.everOccupied = false,
    this.reserved = false,
    this.biaya = const BiayaSewa(),
  });

  /// ID stabil; tidak berubah ketika nomor kamar diedit.
  final int id;
  final int kosId;
  final String nomor;
  final String tipe;
  final int harga;
  final List<String> fasilitas;
  final String kosNama;

  /// Status kamar dihitung dari penghuni aktif (KMR-4), tidak disimpan.
  final int? activePenghuniId;
  final String? activePenghuniNama;
  final bool everOccupied;

  final BiayaSewa biaya;
  final bool reserved;
  bool get available => !occupied && !reserved;
  String get statusLabel => occupied ? 'Terisi' : reserved ? 'Direservasi' : 'Kosong';

  bool get occupied => activePenghuniId != null;
  bool get hasAc => fasilitas.contains('AC');
  bool get kmDalam => fasilitas.contains('KM dalam');

  static List<String> decodeFacilities(String? raw) =>
      (raw == null || raw.isEmpty) ? <String>[] : raw.split('|').where((f) => f.isNotEmpty).toList();

  static String encodeFacilities(Iterable<String> values) => values.toSet().join('|');

  factory Kamar.fromMap(Map<String, Object?> m) => Kamar(
        id: m['id'] as int,
        kosId: m['kos_id'] as int,
        nomor: m['nomor'] as String,
        tipe: m['tipe'] as String,
        harga: m['harga'] as int,
        fasilitas: decodeFacilities(m['fasilitas'] as String?),
        kosNama: (m['kos_nama'] as String?) ?? '',
        activePenghuniId: m['active_penghuni_id'] as int?,
        activePenghuniNama: m['active_penghuni_nama'] as String?,
        everOccupied: ((m['ever_occupied'] as int?) ?? 0) > 0,
        reserved: ((m['reserved'] as int?) ?? 0) == 1,
        biaya: BiayaSewa.fromMap(m),
      );
}
