import 'package:sqflite/sqflite.dart';

import '../models/pembayaran.dart';
import '../models/penghuni.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';

class PembayaranInput {
  const PembayaranInput({
    required this.penghuniId,
    required this.bulan,
    required this.jumlah,
    required this.tanggalBayar,
  });
  final int penghuniId;
  final String bulan;
  final int jumlah;
  final String tanggalBayar;

  void validate() {
    final error = V.month(bulan) ??
        (V.validRupiah(jumlah) ? null : 'Isi nominal bulat lebih dari Rp 0, maksimal Rp 1.000.000.000.') ??
        V.pastOrToday(tanggalBayar, label: 'Tanggal bayar');
    if (error != null) throw DataException(error);
  }
}

class PembayaranDao {
  PembayaranDao(this.db);
  final Database db;

  static const _duplicate = 'Penghuni ini sudah memiliki pembayaran untuk bulan tersebut. Ubah catatan yang sudah ada.';

  static const _select = '''
    SELECT pb.*, ph.nama AS penghuni_nama, ph.tanggal_keluar AS penghuni_keluar, k.id AS kos_id, k.nama AS kos_nama
    FROM pembayaran pb
    JOIN penghuni ph ON ph.id = pb.penghuni_id
    JOIN kamar km ON km.id = ph.kamar_id
    JOIN kos k ON k.id = km.kos_id
  ''';

  /// Daftar pembayaran milik pemilik dengan filter kos & bulan (BYR-5, BYR-7).
  Future<List<Pembayaran>> listForOwner(int actorId, {int? kosId, String? month}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final where = ['k.owner_id = ?'];
    final args = <Object?>[actor.id];
    if (kosId != null) {
      where.add('k.id = ?');
      args.add(kosId);
    }
    if (month != null) {
      where.add('pb.bulan = ?');
      args.add(month);
    }
    final rows = await db.rawQuery(
      '$_select WHERE ${where.join(' AND ')} ORDER BY pb.tanggal_bayar DESC, ph.nama COLLATE NOCASE',
      args,
    );
    return rows.map(Pembayaran.fromMap).toList();
  }

  Future<Pembayaran> getOwned(int actorId, int id) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery('$_select WHERE pb.id = ? AND k.owner_id = ?', [id, actor.id]);
    if (rows.isEmpty) throw const AccessDenied('Catatan pembayaran tidak tersedia untuk akunmu.');
    return Pembayaran.fromMap(rows.first);
  }

  /// Catat pembayaran; satu penghuni satu catatan per bulan (BYR-1, BYR-2).
  Future<int> create(int actorId, PembayaranInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final room = await _ownedResidentRoom(txn, actor.id, input.penghuniId);
      await _ensureNoDuplicate(txn, input.penghuniId, input.bulan);
      try {
        return await txn.insert('pembayaran', {
          'penghuni_id': input.penghuniId,
          'bulan': input.bulan,
          'jumlah': input.jumlah,
          'tanggal_bayar': input.tanggalBayar,
          'nomor_kamar_snapshot': room,
        });
      } catch (e) {
        throw friendlyDbError(e, unique: _duplicate);
      }
    });
  }

  /// Ubah pembayaran. Snapshot nomor kamar dipertahankan bila penghuni sama.
  Future<void> update(int actorId, int id, PembayaranInput input) async {
    input.validate();
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final existing = await txn.rawQuery('$_select WHERE pb.id = ? AND k.owner_id = ?', [id, actor.id]);
      if (existing.isEmpty) throw const AccessDenied('Catatan pembayaran tidak tersedia untuk akunmu.');
      final current = Pembayaran.fromMap(existing.first);
      final room = await _ownedResidentRoom(txn, actor.id, input.penghuniId);
      await _ensureNoDuplicate(txn, input.penghuniId, input.bulan, exceptId: id);
      try {
        await txn.update(
          'pembayaran',
          {
            'penghuni_id': input.penghuniId,
            'bulan': input.bulan,
            'jumlah': input.jumlah,
            'tanggal_bayar': input.tanggalBayar,
            'nomor_kamar_snapshot': current.penghuniId == input.penghuniId ? current.nomorKamarSnapshot : room,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      } catch (e) {
        throw friendlyDbError(e, unique: _duplicate);
      }
    });
  }

  Future<void> delete(int actorId, int id) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final rows = await txn.rawQuery('$_select WHERE pb.id = ? AND k.owner_id = ?', [id, actor.id]);
      if (rows.isEmpty) throw const AccessDenied('Catatan sudah tidak tersedia.');
      await txn.delete('pembayaran', where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Penghuni aktif tanpa catatan pembayaran bulan berjalan (BYR-4, BYR-8).
  Future<List<Penghuni>> unpaid(int actorId, {int? kosId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final month = Clock.currentMonth();
    final rows = await db.rawQuery('''
      SELECT ph.*, km.nomor AS kamar_nomor, km.harga AS harga, k.id AS kos_id, k.nama AS kos_nama
      FROM penghuni ph
      JOIN kamar km ON km.id = ph.kamar_id
      JOIN kos k ON k.id = km.kos_id
      WHERE k.owner_id = ? ${kosId != null ? 'AND k.id = ?' : ''}
        AND ph.tanggal_keluar IS NULL
        AND NOT EXISTS (SELECT 1 FROM pembayaran pb WHERE pb.penghuni_id = ph.id AND pb.bulan = ?)
      ORDER BY ph.nama COLLATE NOCASE
    ''', [actor.id, if (kosId != null) kosId, month]);
    return rows.map(Penghuni.fromMap).toList();
  }

  /// Ringkasan dashboard pemilik dari data miliknya saja (DSB-1..3).
  Future<OwnerDashboard> dashboard(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final month = Clock.currentMonth();
    final o = actor.id;
    final row = (await db.rawQuery('''
      SELECT
        (SELECT COUNT(*) FROM kos WHERE owner_id = ?) AS kos_count,
        (SELECT COUNT(*) FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.owner_id = ?) AS total_rooms,
        (SELECT COUNT(*) FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
           WHERE k.owner_id = ? AND ph.tanggal_keluar IS NULL) AS active_residents,
        (SELECT COALESCE(SUM(pb.jumlah), 0) FROM pembayaran pb JOIN penghuni ph ON ph.id = pb.penghuni_id
           JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
           WHERE k.owner_id = ? AND pb.bulan = ?) AS paid_total,
        (SELECT COUNT(*) FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
           WHERE k.owner_id = ? AND ph.tanggal_keluar IS NULL
             AND NOT EXISTS (SELECT 1 FROM pembayaran pb WHERE pb.penghuni_id = ph.id AND pb.bulan = ?)) AS unpaid_count,
        (SELECT COALESCE(SUM(km.harga), 0) FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
           WHERE k.owner_id = ? AND ph.tanggal_keluar IS NULL
             AND NOT EXISTS (SELECT 1 FROM pembayaran pb WHERE pb.penghuni_id = ph.id AND pb.bulan = ?)) AS unpaid_total
    ''', [o, o, o, o, month, o, month, o, month])).first;
    int v(String k) => (row[k] as int?) ?? 0;
    final active = v('active_residents');
    return OwnerDashboard(
      month: month,
      kosCount: v('kos_count'),
      totalRooms: v('total_rooms'),
      // Satu kamar maksimal satu penghuni aktif, sehingga jumlahnya sama.
      occupiedRooms: active,
      activeResidents: active,
      paidTotal: v('paid_total'),
      unpaidCount: v('unpaid_count'),
      unpaidTotal: v('unpaid_total'),
    );
  }

  /// Nomor kamar penghuni saat ini (untuk snapshot) dengan scope pemilik.
  static Future<String> _ownedResidentRoom(DatabaseExecutor txn, int ownerId, int penghuniId) async {
    final rows = await txn.rawQuery('''
      SELECT km.nomor FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
      WHERE ph.id = ? AND k.owner_id = ?
    ''', [penghuniId, ownerId]);
    if (rows.isEmpty) throw const AccessDenied('Penghuni tidak tersedia untuk akunmu.');
    return rows.first['nomor'] as String;
  }

  static Future<void> _ensureNoDuplicate(DatabaseExecutor txn, int penghuniId, String bulan, {int? exceptId}) async {
    final rows = await txn.rawQuery(
      'SELECT 1 FROM pembayaran WHERE penghuni_id = ? AND bulan = ? AND id <> ? LIMIT 1',
      [penghuniId, bulan, exceptId ?? -1],
    );
    if (rows.isNotEmpty) throw const DataException(_duplicate);
  }

  /// Apakah penghuni sudah punya catatan pada bulan tertentu (pengecekan dini form).
  Future<bool> exists(int actorId, int penghuniId, String bulan, {int? exceptId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery('''
      SELECT 1 FROM pembayaran pb JOIN penghuni ph ON ph.id = pb.penghuni_id
      JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
      WHERE k.owner_id = ? AND pb.penghuni_id = ? AND pb.bulan = ? AND pb.id <> ? LIMIT 1
    ''', [actor.id, penghuniId, bulan, exceptId ?? -1]);
    return rows.isNotEmpty;
  }
}
