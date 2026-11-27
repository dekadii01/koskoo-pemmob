import 'package:sqflite/sqflite.dart';

import '../models/kamar.dart';
import '../models/user.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'kos_dao.dart';

class KamarInput {
  const KamarInput({required this.nomor, required this.tipe, required this.harga, required this.fasilitas});
  final String nomor;
  final String tipe;
  final int harga;
  final List<String> fasilitas;

  void validate() {
    final error = V.requiredText(nomor, 'Nomor kamar', max: 20) ?? V.requiredText(tipe, 'Tipe kamar', max: 40);
    if (error != null) throw DataException(error);
    if (!V.validRupiah(harga)) {
      throw const DataException('Isi harga bulat lebih dari Rp 0, maksimal Rp 1.000.000.000.');
    }
    if (fasilitas.any((f) => !Ref.roomFacilities.contains(f))) {
      throw const DataException('Pilih fasilitas yang tersedia.');
    }
  }

  Map<String, Object?> toMap() => {
        'nomor': nomor.trim(),
        'tipe': tipe.trim(),
        'harga': harga,
        'fasilitas': Kamar.encodeFacilities(fasilitas),
      };
}

class KamarDao {
  KamarDao(this.db);
  final Database db;

  static const _select = '''
    SELECT km.*, k.nama AS kos_nama,
      (SELECT ph.id FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL LIMIT 1) AS active_penghuni_id,
      (SELECT ph.nama FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL LIMIT 1) AS active_penghuni_nama,
      (SELECT COUNT(*) FROM penghuni ph WHERE ph.kamar_id = km.id) AS ever_occupied
    FROM kamar km JOIN kos k ON k.id = km.kos_id
  ''';

  /// Kamar milik pemilik (opsional per kos), status dihitung (KMR-4, KMR-5).
  Future<List<Kamar>> listForOwner(int actorId, {int? kosId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery(
      '$_select WHERE k.owner_id = ? ${kosId != null ? 'AND k.id = ?' : ''} ORDER BY k.nama COLLATE NOCASE, km.nomor COLLATE NOCASE',
      [actor.id, if (kosId != null) kosId],
    );
    final list = rows.map(Kamar.fromMap).toList();
    list.sort((a, b) {
      final byKos = a.kosNama.toLowerCase().compareTo(b.kosNama.toLowerCase());
      return byKos != 0 ? byKos : _naturalCompare(a.nomor, b.nomor);
    });
    return list;
  }

  Future<Kamar> getOwned(int actorId, int kamarId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery('$_select WHERE km.id = ? AND k.owner_id = ?', [kamarId, actor.id]);
    if (rows.isEmpty) throw const AccessDenied('Kamar tidak tersedia untuk akunmu.');
    return Kamar.fromMap(rows.first);
  }

  Future<int> create(int actorId, int kosId, KamarInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      await KosDao.ownedIn(txn, actor.id, kosId);
      await _ensureUniqueNumber(txn, kosId, input.nomor);
      try {
        return await txn.insert('kamar', {...input.toMap(), 'kos_id': kosId});
      } catch (e) {
        throw friendlyDbError(e, unique: 'Nomor kamar sudah digunakan di kos ini.');
      }
    });
  }

  /// Ubah kamar; kos tetap dan ID kamar stabil (KMR-2).
  Future<void> update(int actorId, int kamarId, KamarInput input) async {
    input.validate();
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final kosId = await _ownedKosOfRoom(txn, actor.id, kamarId);
      await _ensureUniqueNumber(txn, kosId, input.nomor, exceptId: kamarId);
      try {
        await txn.update('kamar', input.toMap(), where: 'id = ?', whereArgs: [kamarId]);
      } catch (e) {
        throw friendlyDbError(e, unique: 'Nomor kamar sudah digunakan di kos ini.');
      }
    });
  }

  /// Hapus kamar; ditolak bila pernah memiliki penghuni (KMR-6).
  Future<void> delete(int actorId, int kamarId) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      await _ownedKosOfRoom(txn, actor.id, kamarId);
      final count = Sqflite.firstIntValue(
              await txn.rawQuery('SELECT COUNT(*) FROM penghuni WHERE kamar_id = ?', [kamarId])) ??
          0;
      if (count > 0) {
        throw const DataException('Kamar ini pernah memiliki penghuni sehingga tidak dapat dihapus. Riwayatnya tetap disimpan.');
      }
      try {
        await txn.delete('kamar', where: 'id = ?', whereArgs: [kamarId]);
      } catch (e) {
        throw friendlyDbError(e, foreignKey: 'Kamar masih dipakai data lain sehingga tidak dapat dihapus.');
      }
    });
  }

  /// Kamar kosong pada kos milik sendiri; [includeKamarId] tetap disertakan
  /// (kamar saat ini ketika mengubah penghuni aktif, PNG-2).
  Future<List<Kamar>> emptyRooms(int actorId, int kosId, {int? includeKamarId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    await KosDao.ownedIn(db, actor.id, kosId);
    final rows = await db.rawQuery(
      '$_select WHERE k.id = ? AND k.owner_id = ? AND ($sqlRoomIsEmpty OR km.id = ?)',
      [kosId, actor.id, includeKamarId ?? -1],
    );
    final list = rows.map(Kamar.fromMap).toList()..sort((a, b) => _naturalCompare(a.nomor, b.nomor));
    return list;
  }

  static Future<int> _ownedKosOfRoom(DatabaseExecutor txn, int ownerId, int kamarId) async {
    final rows = await txn.rawQuery(
        'SELECT km.kos_id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE km.id = ? AND k.owner_id = ?',
        [kamarId, ownerId]);
    if (rows.isEmpty) throw const AccessDenied('Kamar tidak tersedia untuk akunmu.');
    return rows.first['kos_id'] as int;
  }

  static Future<void> _ensureUniqueNumber(DatabaseExecutor txn, int kosId, String nomor, {int? exceptId}) async {
    final rows = await txn.rawQuery(
      'SELECT 1 FROM kamar WHERE kos_id = ? AND lower(trim(nomor)) = ? AND id <> ? LIMIT 1',
      [kosId, V.normalizeRoomNumber(nomor), exceptId ?? -1],
    );
    if (rows.isNotEmpty) throw const DataException('Nomor kamar sudah digunakan di kos ini.');
  }

  static int _naturalCompare(String a, String b) {
    final re = RegExp(r'(\d+)|(\D+)');
    final pa = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final pb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
    for (var i = 0; i < pa.length && i < pb.length; i++) {
      final na = int.tryParse(pa[i]);
      final nb = int.tryParse(pb[i]);
      final c = (na != null && nb != null) ? na.compareTo(nb) : pa[i].compareTo(pb[i]);
      if (c != 0) return c;
    }
    return pa.length.compareTo(pb.length);
  }

  static int naturalCompare(String a, String b) => _naturalCompare(a, b);
}
