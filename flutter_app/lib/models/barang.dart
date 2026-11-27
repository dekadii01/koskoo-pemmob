class Barang {
  const Barang({
    required this.id,
    required this.penghuniId,
    required this.nama,
    required this.kategori,
    required this.jumlah,
    required this.kondisi,
    required this.tanggalBeli,
  });

  final int id;
  final int penghuniId;
  final String nama;

  /// Elektronik / Pakaian / Alat Makan / Lainnya
  final String kategori;
  final int jumlah;

  /// Baik / Rusak
  final String kondisi;
  final String tanggalBeli;

  factory Barang.fromMap(Map<String, Object?> m) => Barang(
        id: m['id'] as int,
        penghuniId: m['penghuni_id'] as int,
        nama: m['nama'] as String,
        kategori: m['kategori'] as String,
        jumlah: m['jumlah'] as int,
        kondisi: m['kondisi'] as String,
        tanggalBeli: m['tanggal_beli'] as String,
      );

  static String iconFor(String kategori) => switch (kategori) {
        'Elektronik' => 'laptop',
        'Pakaian' => 'shirt',
        'Alat Makan' => 'utensils',
        _ => 'box',
      };
}
