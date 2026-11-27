import 'package:sqflite/sqflite.dart';

import '../models/kamar.dart';
import '../models/kos.dart';
import '../models/penghuni.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'kos_dao.dart';

class PenghuniInput {
  const PenghuniInput({
    required this.kamarId,
    required this.nama,
    required this.noHp,
    required this.asal,
    required this.tanggalMasuk,
    this.userId,
  });
  final int kamarId;
  final String nama;
  final String noHp;
  final String asal;
  final String tanggalMasuk;
  final int? userId;

  void validate() {
    final error = V.requiredText(nama, 'Nama lengkap', max: 80) ??
        V.phone(noHp) ??
        V.requiredText(asal, 'Asal', max: 80) ??
        V.pastOrToday(tanggalMasuk, label: 'Tanggal masuk');
    if (error != null) throw DataException(error);
  }
}

class TenancyDetail {
  const TenancyDetail({
    required this.penghuni,
    required this.kos,
    required this.ownerNama,
    required this.kamar,
    required this.itemCount,
    required this.unitCount,
  });
  final Penghuni penghuni;
  final Kos kos;
  final String ownerNama;
  final Kamar kamar;
  final int itemCount;
  final int unitCount;
}

class PenghuniDao {
  PenghuniDao(this.db);
  final Database db;

  static const _select = '''
    SELECT ph.*, km.nomor AS kamar_nomor, km.harga AS harga, k.id AS kos_id, k.nama AS kos_nama,
      u.nama AS user_nama, u.email AS user_email,
      (SELECT COUNT(*) FROM pembayaran pb WHERE pb.penghuni_id = ph.id) AS payment_count,
      (SELECT COUNT(*) FROM barang b WHERE b.penghuni_id = ph.id) AS item_count
    FROM penghuni ph
    JOIN kamar km ON km.id = ph.kamar_id
    JOIN kos k ON k.id = km.kos_id
    LEFT JOIN users u ON u.id = ph.user_id
  ''';

  Future<List<Penghuni>> listForOwner(int actorId, {int? kosId}) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery(
      '$_select WHERE k.owner_id = ? ${kosId != null ? 'AND k.id = ?' : ''} ORDER BY ph.nama COLLATE NOCASE',
      [actor.id, if (kosId != null) kosId],
    );
    return rows.map(Penghuni.fromMap).toList();
  }

  Future<Penghuni> getOwned(int actorId, int id) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    return _ownedIn(db, actor.id, id);
  }

  static Future<Penghuni> _ownedIn(DatabaseExecutor txn, int ownerId, int id) async {
    final rows = await txn.rawQuery('$_select WHERE ph.id = ? AND k.owner_id = ?', [id, ownerId]);
    if (rows.isEmpty) throw const AccessDenied('Data penghuni tidak tersedia untuk akunmu.');
    return Penghuni.fromMap(rows.first);
  }

  /// Tambah penghuni ke kamar kosong dalam transaksi (PNG-1..3, PNG-5).
  Future<int> create(int actorId, PenghuniInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      await _ownedRoomKos(txn, actor.id, input.kamarId);
      await _ensureRoomEmpty(txn, input.kamarId);
      if (input.userId != null) await _ensureLinkable(txn, input.userId!);
      try {
        return await txn.insert('penghuni', {
          'kamar_id': input.kamarId,
          'user_id': input.userId,
          'nama': input.nama.trim(),
          'no_hp': V.normalizePhone(input.noHp),
          'asal': input.asal.trim(),
          'tanggal_masuk': input.tanggalMasuk,
          'tanggal_keluar': null,
        });
      } catch (e) {
        throw _constraintMessage(e);
      }
    });
  }

  /// Ubah penghuni.
  ///
  /// - Aktif: kamar boleh dipindah dalam kos yang sama (kamar saat ini atau
  ///   kamar kosong), akun boleh diganti/dilepas (PNG-2, PNG-9).
  /// - Sudah keluar: hanya data pribadi & tanggal masuk; kamar, akun, dan
  ///   tanggal keluar tetap sebagai riwayat (PNG-8).
  Future<void> update(int actorId, int id, PenghuniInput input) async {
    input.validate();
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await _ownedIn(txn, actor.id, id);
      if (!current.isActive) {
        if (input.tanggalMasuk.compareTo(current.tanggalKeluar!) > 0) {
          throw const DataException('Tanggal masuk harus sebelum atau sama dengan tanggal keluar.');
        }
        await txn.update(
          'penghuni',
          {
            'nama': input.nama.trim(),
            'no_hp': V.normalizePhone(input.noHp),
            'asal': input.asal.trim(),
            'tanggal_masuk': input.tanggalMasuk,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
        return;
      }
      final newKosId = await _ownedRoomKos(txn, actor.id, input.kamarId);
      if (newKosId != current.kosId) {
        throw const DataException('Kamar baru harus berada di kos yang sama.');
      }
      if (input.kamarId != current.kamarId) await _ensureRoomEmpty(txn, input.kamarId);
      if (input.userId != null && input.userId != current.userId) {
        await _ensureLinkable(txn, input.userId!, exceptPenghuniId: id);
      }
      try {
        await txn.update(
          'penghuni',
          {
            'kamar_id': input.kamarId,
            'user_id': input.userId,
            'nama': input.nama.trim(),
            'no_hp': V.normalizePhone(input.noHp),
            'asal': input.asal.trim(),
            'tanggal_masuk': input.tanggalMasuk,
          },
          where: 'id = ?',
          whereArgs: [id],
        );
      } catch (e) {
        throw _constraintMessage(e);
      }
    });
  }

  /// Penghuni keluar: isi tanggal keluar, kamar kosong kembali, riwayat tetap (PNG-4).
  Future<void> checkout(int actorId, int id, String tanggalKeluar) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await _ownedIn(txn, actor.id, id);
      if (!current.isActive) throw const DataException('Penghuni ini sudah tidak aktif.');
      final error = V.pastOrToday(tanggalKeluar, label: 'Tanggal keluar');
      if (error != null) throw DataException(error);
      if (tanggalKeluar.compareTo(current.tanggalMasuk) < 0) {
        throw const DataException('Pilih tanggal antara tanggal masuk dan hari ini.');
      }
      await txn.update('penghuni', {'tanggal_keluar': tanggalKeluar}, where: 'id = ?', whereArgs: [id]);
    });
  }

  /// Hapus penghuni; ditolak bila punya pembayaran atau barang (PNG-6).
  Future<void> delete(int actorId, int id) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await _ownedIn(txn, actor.id, id);
      if (current.paymentCount > 0 || current.itemCount > 0) {
        final parts = [
          if (current.paymentCount > 0) '${current.paymentCount} catatan pembayaran',
          if (current.itemCount > 0) '${current.itemCount} barang',
        ];
        throw DataException('Penghuni memiliki ${parts.join(' dan ')} sehingga tidak dapat dihapus.');
      }
      try {
        await txn.delete('penghuni', where: 'id = ?', whereArgs: [id]);
      } catch (e) {
        throw friendlyDbError(e, foreignKey: 'Penghuni masih memiliki data terkait sehingga tidak dapat dihapus.');
      }
    });
  }

  /// Relasi aktif akun pencari (Kos Saya, BRG-7). Null jika tidak terhubung.
  Future<Penghuni?> activeTenancy(int userId) async {
    final user = await requireActor(db, userId);
    if (!user.isPencari) return null;
    final rows = await db.rawQuery(
      '$_select WHERE ph.user_id = ? AND ph.tanggal_keluar IS NULL LIMIT 1',
      [user.id],
    );
    return rows.isEmpty ? null : Penghuni.fromMap(rows.first);
  }

  /// Detail relasi aktif untuk halaman Kos Saya: kos, kamar, pengelola,
  /// ringkasan barang. Null bila akun belum terhubung ke penghuni aktif.
  Future<TenancyDetail?> tenancyDetail(int userId) async {
    final tenancy = await activeTenancy(userId);
    if (tenancy == null) return null;
    final kosRows = await db.rawQuery(
        'SELECT k.*, u.nama AS owner_nama FROM kos k JOIN users u ON u.id = k.owner_id WHERE k.id = ?', [tenancy.kosId]);
    final kamarRows = await db.query('kamar', where: 'id = ?', whereArgs: [tenancy.kamarId], limit: 1);
    final items = (await db.rawQuery(
            'SELECT COUNT(*) AS n, COALESCE(SUM(jumlah), 0) AS units FROM barang WHERE penghuni_id = ?', [tenancy.id]))
        .first;
    return TenancyDetail(
      penghuni: tenancy,
      kos: Kos.fromMap(kosRows.first),
      ownerNama: kosRows.first['owner_nama'] as String,
      kamar: Kamar.fromMap(kamarRows.first),
      itemCount: (items['n'] as int?) ?? 0,
      unitCount: (items['units'] as int?) ?? 0,
    );
  }

  /// Semua penghuni (aktif dan sudah keluar) pada kos milik sendiri, untuk
  /// form pembayaran (BYR-6).
  Future<List<Penghuni>> forKos(int actorId, int kosId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    await KosDao.ownedIn(db, actor.id, kosId);
    final rows = await db.rawQuery('$_select WHERE k.id = ? ORDER BY (ph.tanggal_keluar IS NOT NULL), ph.nama COLLATE NOCASE', [kosId]);
    return rows.map(Penghuni.fromMap).toList();
  }

  // --------------------------------------------------------------- helper

  static Future<int> _ownedRoomKos(DatabaseExecutor txn, int ownerId, int kamarId) async {
    final rows = await txn.rawQuery(
      'SELECT k.id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE km.id = ? AND k.owner_id = ?',
      [kamarId, ownerId],
    );
    if (rows.isEmpty) throw const AccessDenied('Kamar tidak tersedia untuk akunmu.');
    return rows.first['id'] as int;
  }

  static Future<void> _ensureRoomEmpty(DatabaseExecutor txn, int kamarId) async {
    final rows = await txn.rawQuery(
        'SELECT 1 FROM penghuni WHERE kamar_id = ? AND tanggal_keluar IS NULL LIMIT 1', [kamarId]);
    if (rows.isNotEmpty) throw const DataException('Kamar ini sudah ditempati penghuni aktif. Pilih kamar kosong.');
  }

  static Future<void> _ensureLinkable(DatabaseExecutor txn, int userId, {int? exceptPenghuniId}) async {
    final users = await txn.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (users.isEmpty) throw const DataException('Akun pencari tidak ditemukan.');
    final user = AppUser.fromMap(users.first);
    if (!user.isPencari || !user.isActive) {
      throw const DataException('Hanya akun pencari yang aktif yang dapat dihubungkan.');
    }
    final linked = await txn.rawQuery(
      'SELECT 1 FROM penghuni WHERE user_id = ? AND tanggal_keluar IS NULL AND id <> ? LIMIT 1',
      [userId, exceptPenghuniId ?? -1],
    );
    if (linked.isNotEmpty) throw const DataException('Akun ini sudah terhubung ke penghuni aktif lain.');
  }

  static DataException _constraintMessage(Object e) {
    if (e is DatabaseException && e.isUniqueConstraintError()) {
      final text = e.toString();
      if (text.contains('user_id')) return const DataException('Akun ini sudah terhubung ke penghuni aktif lain.');
      return const DataException('Kamar ini sudah ditempati penghuni aktif. Pilih kamar kosong.');
    }
    return friendlyDbError(e);
  }

  /// Hari ini (WITA) untuk default tanggal.
  static String today() => Clock.today();
}
