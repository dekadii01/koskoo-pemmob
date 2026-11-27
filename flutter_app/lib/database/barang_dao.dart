import 'package:sqflite/sqflite.dart';

import '../models/barang.dart';
import '../models/user.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';

class BarangInput {
  const BarangInput({
    required this.nama,
    required this.kategori,
    required this.jumlah,
    required this.kondisi,
    required this.tanggalBeli,
  });
  final String nama;
  final String kategori;
  final int jumlah;
  final String kondisi;
  final String tanggalBeli;

  void validate() {
    final error = V.requiredText(nama, 'Nama barang', max: 80) ??
        (Ref.itemCategories.contains(kategori) ? null : 'Pilih kategori barang.') ??
        (jumlah >= 1 ? null : 'Jumlah harus berupa angka bulat minimal 1.') ??
        (Ref.itemConditions.contains(kondisi) ? null : 'Pilih kondisi barang.') ??
        V.pastOrToday(tanggalBeli, label: 'Tanggal beli');
    if (error != null) throw DataException(error);
  }

  Map<String, Object?> toMap() => {
        'nama': nama.trim(),
        'kategori': kategori,
        'jumlah': jumlah,
        'kondisi': kondisi,
        'tanggal_beli': tanggalBeli,
      };
}

/// Barang hanya dapat diakses penghuni terkait melalui relasi aktif
/// `penghuni.user_id` (BRG-6, aturan 11).
class BarangDao {
  BarangDao(this.db);
  final Database db;

  static Future<int> _activePenghuniId(DatabaseExecutor txn, int actorId) async {
    await requireActor(txn, actorId, roles: {Role.pencari});
    final rows = await txn.rawQuery(
      'SELECT id FROM penghuni WHERE user_id = ? AND tanggal_keluar IS NULL LIMIT 1',
      [actorId],
    );
    if (rows.isEmpty) throw const AccessDenied('Catatan barang tersedia setelah akunmu terhubung sebagai penghuni aktif.');
    return rows.first['id'] as int;
  }

  Future<List<Barang>> list(int actorId) async {
    final penghuniId = await _activePenghuniId(db, actorId);
    final rows = await db.query('barang', where: 'penghuni_id = ?', whereArgs: [penghuniId], orderBy: 'nama COLLATE NOCASE');
    return rows.map(Barang.fromMap).toList();
  }

  Future<Barang> get(int actorId, int id) async {
    final penghuniId = await _activePenghuniId(db, actorId);
    final rows = await db.query('barang', where: 'id = ? AND penghuni_id = ?', whereArgs: [id, penghuniId], limit: 1);
    if (rows.isEmpty) throw const AccessDenied('Barang ini sudah dihapus atau tidak tersedia untuk akunmu.');
    return Barang.fromMap(rows.first);
  }

  Future<int> create(int actorId, BarangInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final penghuniId = await _activePenghuniId(txn, actorId);
      try {
        return await txn.insert('barang', {...input.toMap(), 'penghuni_id': penghuniId});
      } catch (e) {
        throw friendlyDbError(e);
      }
    });
  }

  Future<void> update(int actorId, int id, BarangInput input) async {
    input.validate();
    await db.transaction((txn) async {
      final penghuniId = await _activePenghuniId(txn, actorId);
      final count = await txn.update('barang', input.toMap(),
          where: 'id = ? AND penghuni_id = ?', whereArgs: [id, penghuniId]);
      if (count == 0) throw const AccessDenied('Barang mungkin sudah tidak tersedia atau bukan milik akunmu.');
    });
  }

  Future<void> delete(int actorId, int id) async {
    await db.transaction((txn) async {
      final penghuniId = await _activePenghuniId(txn, actorId);
      final count = await txn.delete('barang', where: 'id = ? AND penghuni_id = ?', whereArgs: [id, penghuniId]);
      if (count == 0) throw const AccessDenied('Barang tidak tersedia untuk akunmu.');
    });
  }
}
