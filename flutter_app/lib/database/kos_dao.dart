import 'package:sqflite/sqflite.dart';

import '../models/kamar.dart';
import '../models/kos.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'availability.dart';

/// Data form kos (KOS-1, KOS-6).
class KosInput {
  const KosInput({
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
  final String nama;
  final String alamat;
  final String kota;
  final String jenis;
  final String noWa;
  final double latitude;
  final double longitude;
  final String? fotoPath;
  final String? deskripsi;
  final int? luasKamar;

  /// Validasi ulang di lapisan data (aturan bisnis 8).
  void validate() {
    final error = V.requiredText(nama, 'Nama kos', max: 80) ??
        V.requiredText(alamat, 'Alamat', max: 240) ??
        V.region(kota) ??
        V.kosType(jenis) ??
        V.phone(noWa, label: 'nomor WhatsApp') ??
        V.point(latitude, longitude);
    if (error != null) throw DataException(error);
    if (deskripsi != null && deskripsi!.trim().length > 600) {
      throw const DataException('Deskripsi maksimal 600 karakter.');
    }
    if (luasKamar != null && (luasKamar! < 1 || luasKamar! > 500)) {
      throw const DataException('Luas kamar harus antara 1 dan 500 m².');
    }
  }

  Map<String, Object?> toMap() => {
        'nama': nama.trim(),
        'alamat': alamat.trim(),
        'kota': kota,
        'jenis': jenis,
        'no_wa': V.normalizePhone(noWa),
        'foto_path': fotoPath,
        'latitude': latitude,
        'longitude': longitude,
        'deskripsi': (deskripsi == null || deskripsi!.trim().isEmpty) ? null : deskripsi!.trim(),
        'luas_kamar': luasKamar,
      };
}

class KosDao {
  KosDao(this.db);
  final Database db;

  // --------------------------------------------------------------- Publik

  /// Kos dengan kamar kosong & rating terhitung untuk pencari/tamu.
  ///
  /// [onlyPublic]: hanya pemilik aktif + terverifikasi (CRI-1). Filter
  /// "minimal satu kamar kosong" diterapkan pemanggil via [KosListing.isSearchable].
  Future<List<KosListing>> listListings({bool onlyPublic = true, Iterable<int>? ids, String? start, String? end}) async {
    if (start != null && end != null) Availability.validate(start, end);
    final where = <String>[];
    final args = <Object?>[];
    if (onlyPublic) where.add("u.status_aktif = 'aktif' AND u.status_verifikasi = 'approved'");
    if (ids != null) {
      final list = ids.toList();
      if (list.isEmpty) return [];
      where.add('k.id IN (${List.filled(list.length, '?').join(',')})');
      args.addAll(list);
    }
    final kosRows = await db.rawQuery('''
      SELECT k.*, u.nama AS owner_nama,
        (u.status_aktif = 'aktif' AND u.status_verifikasi = 'approved') AS is_public,
        (SELECT COUNT(*) FROM kamar km WHERE km.kos_id = k.id) AS total_rooms,
        (SELECT AVG(rating) FROM ulasan ul WHERE ul.kos_id = k.id) AS rating_avg,
        (SELECT COUNT(*) FROM ulasan ul WHERE ul.kos_id = k.id) AS review_count
      FROM kos k JOIN users u ON u.id = k.owner_id
      ${where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}'}
      ORDER BY k.nama COLLATE NOCASE
    ''', args);
    if (kosRows.isEmpty) return [];
    final kosIds = kosRows.map((r) => r['id'] as int).toList();
    final roomRows = await db.rawQuery('''
      SELECT km.* FROM kamar km
      WHERE km.kos_id IN (${List.filled(kosIds.length, '?').join(',')}) AND ${start == null || end == null ? sqlRoomIsEmpty : Availability.predicate}
      ORDER BY km.harga, km.nomor COLLATE NOCASE
    ''', [...kosIds, if (start != null && end != null) ...Availability.args(start, end)]);
    final roomsByKos = <int, List<Kamar>>{};
    for (final r in roomRows) {
      final room = Kamar.fromMap(r);
      roomsByKos.putIfAbsent(room.kosId, () => []).add(room);
    }
    return kosRows
        .map((r) => KosListing(
              kos: Kos.fromMap(r),
              ownerNama: r['owner_nama'] as String,
              emptyRooms: roomsByKos[r['id'] as int] ?? const [],
              totalRooms: (r['total_rooms'] as int?) ?? 0,
              ratingAvg: (r['rating_avg'] as num?)?.toDouble(),
              reviewCount: (r['review_count'] as int?) ?? 0,
              isPublic: ((r['is_public'] as int?) ?? 0) == 1,
            ))
        .toList();
  }

  /// Kos yang tampil di Beranda/Cari: publik dan punya kamar kosong.
  Future<List<KosListing>> searchable({String? start, String? end}) async =>
      (await listListings(start: start, end: end)).where((l) => l.isSearchable).toList();

  /// Detail kos untuk tamu/pencari. Kos pemilik pending/nonaktif ditolak,
  /// termasuk akses langsung lewat ID (AUTH-8).
  Future<KosListing> publicDetail(int kosId, {String? start, String? end}) async {
    final rows = await listListings(onlyPublic: false, ids: [kosId], start: start, end: end);
    if (rows.isEmpty) throw const DataException('Kos ini sudah tidak tersedia.');
    if (!rows.first.isPublic) throw const AccessDenied('Kos ini belum tersedia untuk publik.');
    return rows.first;
  }

  // -------------------------------------------------------------- Pemilik

  Future<List<OwnedKos>> listOwned(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery('''
      SELECT k.*,
        (SELECT COUNT(*) FROM kamar km WHERE km.kos_id = k.id) AS total_rooms,
        (SELECT COUNT(*) FROM kamar km WHERE km.kos_id = k.id AND EXISTS
          (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL)) AS occupied_rooms,
        (SELECT COUNT(DISTINCT km.id) FROM pengajuan pj JOIN kamar km ON km.id = pj.kamar_id
          WHERE km.kos_id = k.id AND $sqlReservationHolds
            AND NOT EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL)) AS reserved_rooms
      FROM kos k WHERE k.owner_id = ?
      ORDER BY k.nama COLLATE NOCASE
    ''', [actor.id]);
    return rows
        .map((r) => OwnedKos(
              kos: Kos.fromMap(r),
              totalRooms: (r['total_rooms'] as int?) ?? 0,
              occupiedRooms: (r['occupied_rooms'] as int?) ?? 0,
              reservedRooms: (r['reserved_rooms'] as int?) ?? 0,
            ))
        .toList();
  }

  /// Lookup kos berdasarkan ID dengan scope `owner_id` (KOS-2, aturan 11).
  Future<Kos> getOwned(int actorId, int kosId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    return ownedIn(db, actor.id, kosId);
  }

  static Future<Kos> ownedIn(DatabaseExecutor txn, int ownerId, int kosId) async {
    final rows = await txn.query('kos', where: 'id = ? AND owner_id = ?', whereArgs: [kosId, ownerId], limit: 1);
    if (rows.isEmpty) throw const AccessDenied('Kos tidak tersedia untuk akunmu.');
    return Kos.fromMap(rows.first);
  }

  Future<int> create(int actorId, KosInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      try {
        return await txn.insert('kos', {...input.toMap(), 'owner_id': actor.id, 'dibuat_pada': Clock.today()});
      } catch (e) {
        throw friendlyDbError(e);
      }
    });
  }

  /// Mengubah kos milik sendiri. Mengembalikan path foto lama bila diganti,
  /// agar pemanggil dapat membersihkan file milik aplikasi.
  Future<String?> update(int actorId, int kosId, KosInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await ownedIn(txn, actor.id, kosId);
      try {
        await txn.update('kos', input.toMap(), where: 'id = ? AND owner_id = ?', whereArgs: [kosId, actor.id]);
      } catch (e) {
        throw friendlyDbError(e);
      }
      return current.fotoPath != input.fotoPath ? current.fotoPath : null;
    });
  }

  /// Hapus kos milik sendiri; ditolak bila masih memiliki kamar (KOS-3).
  /// Favorit/ulasan ikut dihapus dalam transaksi. Mengembalikan path foto.
  Future<String?> delete(int actorId, int kosId) async {
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final kos = await ownedIn(txn, actor.id, kosId);
      await _deleteGuarded(txn, kos);
      return kos.fotoPath;
    });
  }

  Future<void> _deleteGuarded(DatabaseExecutor txn, Kos kos) async {
    final rooms = Sqflite.firstIntValue(await txn.rawQuery('SELECT COUNT(*) FROM kamar WHERE kos_id = ?', [kos.id])) ?? 0;
    if (rooms > 0) {
      throw DataException('Kos masih memiliki $rooms kamar sehingga tidak dapat dihapus. Hapus kamarnya terlebih dahulu.');
    }
    await txn.delete('favorit', where: 'kos_id = ?', whereArgs: [kos.id]);
    await txn.delete('ulasan', where: 'kos_id = ?', whereArgs: [kos.id]);
    try {
      await txn.delete('kos', where: 'id = ?', whereArgs: [kos.id]);
    } catch (e) {
      throw friendlyDbError(e, foreignKey: 'Kos masih memiliki data terkait sehingga tidak dapat dihapus.');
    }
  }

  // ---------------------------------------------------------------- Admin

  Future<List<AdminKos>> listForAdmin(int actorId) async {
    await requireActor(db, actorId, roles: {Role.admin});
    final rows = await db.rawQuery('''
      SELECT k.*, u.nama AS owner_nama, u.status_aktif AS owner_aktif, u.status_verifikasi AS owner_verifikasi,
        (SELECT COUNT(*) FROM kamar km WHERE km.kos_id = k.id) AS total_rooms,
        (SELECT COUNT(*) FROM kamar km WHERE km.kos_id = k.id AND $sqlRoomIsEmpty) AS empty_rooms,
        (SELECT AVG(rating) FROM ulasan ul WHERE ul.kos_id = k.id) AS rating_avg,
        (SELECT COUNT(*) FROM ulasan ul WHERE ul.kos_id = k.id) AS review_count
      FROM kos k JOIN users u ON u.id = k.owner_id
      ORDER BY k.nama COLLATE NOCASE
    ''');
    return rows
        .map((r) => AdminKos(
              kos: Kos.fromMap(r),
              owner: r['owner_nama'] as String,
              ownerActive: r['owner_aktif'] == 'aktif',
              ownerVerification: r['owner_verifikasi'] as String?,
              totalRooms: (r['total_rooms'] as int?) ?? 0,
              emptyRooms: (r['empty_rooms'] as int?) ?? 0,
              ratingAvg: (r['rating_avg'] as num?)?.toDouble(),
              reviewCount: (r['review_count'] as int?) ?? 0,
            ))
        .toList();
  }

  /// Hapus kos oleh admin dengan guard kamar (ADM-4, ADM-5).
  Future<String?> adminDelete(int actorId, int kosId) async {
    return db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.admin});
      final rows = await txn.query('kos', where: 'id = ?', whereArgs: [kosId], limit: 1);
      if (rows.isEmpty) throw const DataException('Kos sudah tidak tersedia.');
      final kos = Kos.fromMap(rows.first);
      await _deleteGuarded(txn, kos);
      return kos.fotoPath;
    });
  }

  /// Jumlah kos lain yang memakai path foto yang sama (untuk pembersihan file).
  Future<int> photoUsage(String path) async =>
      Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM kos WHERE foto_path = ?', [path])) ?? 0;
}
