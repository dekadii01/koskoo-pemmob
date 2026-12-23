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

  /// Kunci JSON sama dengan nama kolom tabel `barang`.
  factory Barang.fromJson(Map<String, dynamic> json) => Barang(
        id: json['id'] as int,
        penghuniId: json['penghuni_id'] as int,
        nama: json['nama'] as String,
        kategori: json['kategori'] as String,
        jumlah: json['jumlah'] as int,
        kondisi: json['kondisi'] as String,
        tanggalBeli: json['tanggal_beli'] as String,
      );

  /// Baris SQLite memakai kunci yang sama dengan JSON.
  factory Barang.fromMap(Map<String, Object?> m) => Barang.fromJson(m);

  Map<String, dynamic> toJson() => {
        'id': id,
        'penghuni_id': penghuniId,
        'nama': nama,
        'kategori': kategori,
        'jumlah': jumlah,
        'kondisi': kondisi,
        'tanggal_beli': tanggalBeli,
      };

  static String iconFor(String kategori) => switch (kategori) {
        'Elektronik' => 'laptop',
        'Pakaian' => 'shirt',
        'Alat Makan' => 'utensils',
        _ => 'box',
      };
}
