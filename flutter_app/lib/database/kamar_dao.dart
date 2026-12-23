import 'package:sqflite/sqflite.dart';

import '../models/kamar.dart';
import '../models/biaya_sewa.dart';
import '../models/user.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'kos_dao.dart';

class KamarInput {
  const KamarInput({required this.nomor, required this.tipe, required this.harga, required this.fasilitas, this.biaya = const BiayaSewa()});
  final String nomor;
  final String tipe;
  final int harga;
  final List<String> fasilitas;
  final BiayaSewa biaya;

  void validate() {
    final error = V.requiredText(nomor, 'Nomor kamar', max: 20) ?? V.requiredText(tipe, 'Tipe kamar', max: 40);
    if (error != null) throw DataException(error);
    if (!V.validRupiah(harga)) {
      throw const DataException('Isi harga bulat lebih dari Rp 0, maksimal Rp 1.000.000.000.');
    }
    if (biaya.deposit < 0 || biaya.deposit > 1000000000 || !BiayaSewa.options.contains(biaya.listrik) || !BiayaSewa.options.contains(biaya.air)) {
      throw const DataException('Isi deposit dan aturan utilitas yang valid.');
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
        'deposit': biaya.deposit, 'listrik': biaya.listrik, 'air': biaya.air,
      };
}

class KamarDao {
  KamarDao(this.db);
  final Database db;

  static String get _select => '''
    SELECT km.*, k.nama AS kos_nama,
      (SELECT ph.id FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL LIMIT 1) AS active_penghuni_id,
      (SELECT ph.nama FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL LIMIT 1) AS active_penghuni_nama,
      (SELECT COUNT(*) FROM penghuni ph WHERE ph.kamar_id = km.id) AS ever_occupied,
      EXISTS (SELECT 1 FROM pengajuan pj WHERE pj.kamar_id = km.id AND $sqlReservationHolds)
        AND NOT EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL) AS reserved
    FROM kamar km JOIN kos k ON k.id = km.kos_id
  ''';

  /// Kamar milik pemilik (opsional per kos), status dihitung (KMR-4, KMR-5).
  Future<List<Kamar>> listForOwner(int actorId, {int? kosId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery(
      '$_select WHERE k.owner_id = ? ${kosId != null ? 'AND k.id = ?' : ''} ORDER BY k.nama COLLATE NOCASE, km.nomor COLLATE NOCASE',
      [actor.id, ?kosId],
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

  /// Hapus kamar; ditolak bila pernah memiliki penghuni (KMR-6), direservasi,
  /// atau masih punya pengajuan menunggu. Riwayat pengajuan final ikut terhapus.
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
      await ensureRoomUnreserved(txn, kamarId);
      final waiting = await txn.query('pengajuan', columns: ['id'],
          where: "kamar_id = ? AND status = 'menunggu'", whereArgs: [kamarId], limit: 1);
      if (waiting.isNotEmpty) {
        throw const DataException('Masih ada pengajuan sewa yang menunggu untuk kamar ini. Putuskan dahulu di Pengajuan Sewa.');
      }
      try {
        await txn.delete('kamar', where: 'id = ?', whereArgs: [kamarId]);
      } catch (e) {
        throw friendlyDbError(e, foreignKey: 'Kamar masih dipakai data lain sehingga tidak dapat dihapus.');
      }
    });
  }

  static Future<int> _ownedKosOfRoom(DatabaseExecutor txn, int ownerId, int kamarId) async {
    final rows = await txn.rawQuery(
        'SELECT km.kos_id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE km.id = ? AND k.owner_id = ?',
        [kamarId, ownerId]);
    if (rows.isEmpty) throw const AccessDenied('Kamar tidak tersedia untuk akunmu.');
    return rows.first['kos_id'] as int;
  }

  static Future<void> _ensureUniqueNumber(DatabaseExecutor txn, int kosId, String nomor, {int? exceptId}) async {
    // Dibandingkan di Dart karena lower() SQLite hanya mengenal huruf ASCII.
    final rows = await txn.query('kamar', columns: ['nomor'],
        where: 'kos_id = ? AND id <> ?', whereArgs: [kosId, exceptId ?? -1]);
    final wanted = V.normalizeRoomNumber(nomor);
    if (rows.any((r) => V.normalizeRoomNumber(r['nomor'] as String) == wanted)) throw const DataException('Nomor kamar sudah digunakan di kos ini.');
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
}
