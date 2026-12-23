import 'package:sqflite/sqflite.dart';

import '../models/kamar.dart';
import '../models/kos.dart';
import '../models/penghuni.dart';
import '../models/sewa_lanjutan.dart';
import '../models/tagihan.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'tagihan_dao.dart';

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

/// Akibat check-out terhadap tagihan dan deposit; dihitung per tanggal keluar.
class CheckoutImpact {
  const CheckoutImpact({required this.bills, required this.depositHeld});
  final List<Tagihan> bills;

  /// Deposit diterima dikurangi yang sudah dikembalikan.
  final int depositHeld;

  bool _after(Tagihan t, String date) => t.mulai.compareTo(date) >= 0;

  /// Sisa tagihan untuk periode yang sudah dimulai sebelum [date].
  int outstanding(String date) => bills.where((t) => !_after(t, date)).fold(0, (sum, t) => sum + t.sisa);

  /// Tagihan yang dihapus oleh [TagihanDao.syncIn] setelah check-out.
  List<Tagihan> removed(String date) => bills.where((t) => _after(t, date) && t.pembayaranId == null).toList();

  /// Uang yang sudah diterima untuk periode setelah [date].
  int prepaidAfter(String date) => bills.where((t) => _after(t, date)).fold(0, (sum, t) => sum + t.dibayar);
}

class PenghuniDao {
  PenghuniDao(this.db);
  final Database db;

  static String get _select => '''
    SELECT ph.*, km.nomor AS kamar_nomor,
      COALESCE((SELECT t.jumlah FROM tagihan t WHERE t.penghuni_id = ph.id
        AND t.mulai <= '${Clock.today()}'
        ORDER BY t.mulai DESC LIMIT 1), ph.harga_sewa, km.harga) AS harga,
      k.id AS kos_id, k.nama AS kos_nama,
      u.nama AS user_nama, u.email AS user_email, u.status_aktif AS user_status,
      (SELECT COUNT(*) FROM pembayaran pb WHERE pb.penghuni_id = ph.id) AS payment_count,
      (SELECT COUNT(*) FROM barang b WHERE b.penghuni_id = ph.id) AS item_count,
      (SELECT COUNT(*) FROM tagihan t WHERE t.penghuni_id = ph.id) AS bill_count,
      (SELECT COUNT(*) FROM sewa_lanjutan sl WHERE sl.penghuni_id = ph.id) AS change_count,
      EXISTS (SELECT 1 FROM pengajuan pj WHERE pj.penghuni_id = ph.id) AS from_request
    FROM penghuni ph
    JOIN kamar km ON km.id = ph.kamar_id
    JOIN kos k ON k.id = km.kos_id
    LEFT JOIN users u ON u.id = ph.user_id
  ''';

  Future<List<Penghuni>> listForOwner(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery(
      '$_select WHERE k.owner_id = ? ORDER BY ph.nama COLLATE NOCASE',
      [actor.id],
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
      await ensureRoomUnreserved(txn, input.kamarId);
      await _ensureNoOverlap(txn, input.kamarId, input.tanggalMasuk);
      if (input.userId != null) await ensureLinkable(txn, input.userId!);
      final room = (await txn.query('kamar', columns: ['harga', 'deposit'], where: 'id = ?', whereArgs: [input.kamarId])).first;
      try {
        return await txn.insert('penghuni', {
          'kamar_id': input.kamarId,
          'user_id': input.userId,
          'nama': input.nama.trim(),
          'no_hp': V.normalizePhone(input.noHp),
          'asal': input.asal.trim(),
          'tanggal_masuk': input.tanggalMasuk,
          'tanggal_keluar': null,
          'tagihan_mulai': Clock.currentMonth(),
          'deposit_wajib': room['deposit'],
          'harga_sewa': room['harga'],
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
  /// - Pindah kamar: tarif kamar baru berlaku mulai tagihan berikutnya;
  ///   tagihan yang sudah terbit tetap. Deposit mengikuti kamar baru hanya
  ///   bila belum ada deposit yang dicatat diterima.
  /// - Sudah keluar: hanya data pribadi & tanggal masuk; kamar, akun, dan
  ///   tanggal keluar tetap sebagai riwayat (PNG-8).
  Future<void> update(int actorId, int id, PenghuniInput input) async {
    input.validate();
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await _ownedIn(txn, actor.id, id);
      if (current.akhirSewa != null && input.tanggalMasuk != current.tanggalMasuk) {
        throw const DataException('Tanggal check-in hunian dengan kontrak tidak dapat diubah.');
      }
      if (input.kamarId != current.kamarId || input.userId != current.userId || input.tanggalMasuk != current.tanggalMasuk) {
        if (await _hasOpenChange(txn, id)) throw const DataException('Selesaikan pengajuan perpanjangan/keluar sebelum mengubah kamar, akun, atau tanggal masuk.');
      }
      if (!current.isActive) {
        if (input.tanggalMasuk.compareTo(current.tanggalKeluar!) > 0) {
          throw const DataException('Tanggal masuk harus sebelum atau sama dengan tanggal keluar.');
        }
        await _changeStart(txn, current, input.tanggalMasuk);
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
      final moveTerms = <String, Object?>{};
      if (input.kamarId != current.kamarId) {
        await _ensureRoomEmpty(txn, input.kamarId);
        await ensureRoomUnreserved(txn, input.kamarId);
        if (current.akhirSewa != null) throw const DataException('Hunian dengan periode kontrak tidak bisa dipindahkan. Selesaikan sewa lalu buat reservasi baru.');
        // Terbitkan dulu tagihan sampai bulan berjalan dengan tarif dan kamar
        // lama, termasuk bulan yang terlewat saat aplikasi tidak dibuka.
        await TagihanDao.syncIn(txn);
        final room = (await txn.query('kamar', columns: ['harga', 'deposit'], where: 'id = ?', whereArgs: [input.kamarId])).first;
        moveTerms['harga_sewa'] = room['harga'];
        if (current.depositDiterima == 0) moveTerms['deposit_wajib'] = room['deposit'];
      }
      await _changeStart(txn, current, input.tanggalMasuk);
      if (input.userId != null && input.userId != current.userId) {
        await ensureLinkable(txn, input.userId!, exceptPenghuniId: id);
      }
      try {
        await txn.update(
          'penghuni',
          {
            'kamar_id': input.kamarId,
            ...moveTerms,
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

  /// Koreksi tanggal masuk: periksa riwayat kamar, lalu sesuaikan tagihan.
  static Future<void> _changeStart(DatabaseExecutor txn, Penghuni current, String masuk) async {
    if (masuk == current.tanggalMasuk) return;
    await _ensureNoOverlap(txn, current.kamarId, masuk,
        keluar: current.tanggalKeluar, exceptId: current.id, previousStart: current.tanggalMasuk);
    await TagihanDao.syncIn(txn);
    await TagihanDao.shiftStartIn(txn, current.id, masuk);
  }

  /// Menolak periode [masuk, keluar) yang beririsan dengan penghuni lain di
  /// kamar yang sama. Keluar dan masuk pada hari yang sama tetap boleh.
  ///
  /// [previousStart]: irisan yang sudah ada sebelum koreksi diabaikan, karena
  /// penghuni yang pernah pindah kamar membawa tanggal masuk dari kamar lama.
  static Future<void> _ensureNoOverlap(DatabaseExecutor txn, int kamarId, String masuk,
      {String? keluar, int exceptId = -1, String? previousStart}) async {
    final rows = await txn.rawQuery('''SELECT nama, tanggal_keluar FROM penghuni
      WHERE kamar_id = ? AND id <> ? AND tanggal_masuk < ? AND COALESCE(tanggal_keluar, '9999-12-31') > ?
        AND COALESCE(tanggal_keluar, '9999-12-31') <= ? LIMIT 1''',
        [kamarId, exceptId, keluar ?? '9999-12-31', masuk, previousStart ?? '9999-12-31']);
    if (rows.isEmpty) return;
    final until = rows.first['tanggal_keluar'] as String?;
    throw DataException(until == null
        ? 'Tanggal ini bertabrakan dengan penghuni lain di kamar yang sama.'
        : 'Kamar ini masih ditempati ${rows.first['nama']} sampai ${Fmt.date(until)}. Pilih tanggal masuk setelahnya.');
  }

  /// Penghuni keluar: isi tanggal keluar, kamar kosong kembali, riwayat tetap (PNG-4).
  Future<void> checkout(int actorId, int id, String tanggalKeluar) async {
    await db.transaction((txn) => checkoutIn(txn, actorId, id, tanggalKeluar));
  }

  /// Data untuk ringkasan sebelum check-out; tidak mengubah hunian.
  Future<CheckoutImpact> checkoutImpact(int actorId, int id) => db.transaction((txn) async {
        final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
        await _ownedIn(txn, actor.id, id);
        await TagihanDao.syncIn(txn);
        final bills = await txn.rawQuery('${TagihanDao.select} WHERE t.penghuni_id = ? ORDER BY t.mulai', [id]);
        final row = (await txn.query('penghuni',
            columns: ['deposit_diterima', 'deposit_dikembalikan'], where: 'id = ?', whereArgs: [id])).first;
        return CheckoutImpact(
          bills: bills.map(Tagihan.fromMap).toList(),
          depositHeld: (row['deposit_diterima'] as int) - (row['deposit_dikembalikan'] as int),
        );
      });

  static Future<void> checkoutIn(DatabaseExecutor txn, int actorId, int id, String tanggalKeluar) async {
    final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
    final current = await _ownedIn(txn, actor.id, id);
    if (!current.isActive) throw const DataException('Penghuni ini sudah tidak aktif.');
    final error = V.pastOrToday(tanggalKeluar, label: 'Tanggal keluar');
    if (error != null) throw DataException(error);
    if (tanggalKeluar.compareTo(current.tanggalMasuk) < 0) {
      throw const DataException('Pilih tanggal antara tanggal masuk dan hari ini.');
    }
    await txn.update('penghuni', {'tanggal_keluar': tanggalKeluar}, where: 'id = ?', whereArgs: [id]);
    await txn.update('sewa_lanjutan', {'status': 'selesai', 'keluar_aktual': tanggalKeluar,
      'diputuskan_pada': Clock.today()},
      where: "penghuni_id = ? AND jenis = 'keluar' AND status IN ('menunggu', 'disetujui')", whereArgs: [id]);
    await txn.update('sewa_lanjutan', {'status': 'dibatalkan',
      'alasan': 'Hunian telah diakhiri oleh pemilik.', 'diputuskan_pada': Clock.today()},
      where: "penghuni_id = ? AND jenis = 'perpanjangan' AND status = 'menunggu'", whereArgs: [id]);
    await TagihanDao.syncIn(txn);
  }

  /// Hapus penghuni; ditolak bila punya riwayat yang perlu disimpan (PNG-6,
  /// lihat [Penghuni.deleteBlockers]). Tagihan otomatis yang belum pernah
  /// dibayar ikut dihapus, sehingga salah input masih bisa dibatalkan.
  Future<void> delete(int actorId, int id) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final current = await _ownedIn(txn, actor.id, id);
      final blockers = current.deleteBlockers;
      if (blockers.isNotEmpty) {
        throw DataException('Penghuni memiliki ${blockers.join(', ')} sehingga tidak dapat dihapus.'
            '${current.isActive ? ' Gunakan Penghuni Keluar untuk mengakhiri hunian.' : ''}');
      }
      // Yang tersisa hanya tagihan otomatis yang belum pernah dibayar.
      await txn.delete('tagihan', where: 'penghuni_id = ?', whereArgs: [id]);
      try {
        await txn.delete('penghuni', where: 'id = ?', whereArgs: [id]);
      } catch (e) {
        throw friendlyDbError(e, foreignKey: 'Penghuni masih memiliki data terkait sehingga tidak dapat dihapus.');
      }
    });
  }

  /// Pencari melepas tautan yang dibuat pemilik tanpa pengajuan darinya
  /// ("Ini bukan hunian saya"). Data penghuni dan kamar milik pemilik tetap.
  Future<void> unlinkSelf(int actorId, int id) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pencari});
      final rows = await txn.rawQuery('$_select WHERE ph.id = ? AND ph.user_id = ? AND ph.tanggal_keluar IS NULL', [id, actor.id]);
      if (rows.isEmpty) throw const AccessDenied('Hunian ini tidak terhubung ke akunmu.');
      final current = Penghuni.fromMap(rows.first);
      if (!current.canUnlink) {
        throw const DataException('Hunian ini berasal dari pengajuanmu. Gunakan Ajukan keluar untuk mengakhirinya.');
      }
      if (current.itemCount > 0) {
        throw DataException('Hapus ${current.itemCount} barang di Barang Saya dahulu agar catatanmu tidak tertinggal di hunian ini.');
      }
      if (await _hasOpenChange(txn, id)) throw const DataException('Batalkan pengajuan perpanjangan atau keluar yang masih aktif dahulu.');
      await txn.update('penghuni', {'user_id': null}, where: 'id = ?', whereArgs: [id]);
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

  // --------------------------------------------------------------- helper

  /// Ada pengajuan perpanjangan/keluar yang belum selesai.
  static Future<bool> _hasOpenChange(DatabaseExecutor txn, int id) async => (await txn.query('sewa_lanjutan',
      columns: ['id'], where: 'penghuni_id = ? AND ${SewaLanjutan.sqlOpen}', whereArgs: [id], limit: 1)).isNotEmpty;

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

  /// Akun pencari aktif, tanpa reservasi, dan belum terhubung ke hunian lain.
  static Future<void> ensureLinkable(DatabaseExecutor txn, int userId, {int? exceptPenghuniId}) async {
    final users = await txn.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (users.isEmpty) throw const DataException('Akun pencari tidak ditemukan.');
    final user = AppUser.fromMap(users.first);
    if (!user.isPencari || !user.isActive) {
      throw const DataException('Hanya akun pencari yang aktif yang dapat dihubungkan.');
    }
    final reserved = await txn.query('pengajuan', columns: ['id'],
      where: "user_id = ? AND status = 'diterima' AND penghuni_id IS NULL", whereArgs: [userId], limit: 1);
    if (reserved.isNotEmpty) {
      throw const DataException('Akun ini memiliki reservasi. Gunakan Konfirmasi check-in dari Pengajuan Sewa atau batalkan reservasinya dahulu.');
    }
    final linked = await txn.rawQuery(
      'SELECT 1 FROM penghuni WHERE user_id = ? AND tanggal_keluar IS NULL AND id <> ? LIMIT 1',
      [userId, exceptPenghuniId ?? -1],
    );
    if (linked.isNotEmpty) throw const DataException('Akun ini sudah terhubung ke penghuni aktif lain.');
  }

  static DataException _constraintMessage(Object e) {
    if (e is DatabaseException && e.isUniqueConstraintError()) {
      // Teks error juga memuat SQL-nya, jadi cocokkan nama lengkap dari SQLite.
      if (e.toString().contains('penghuni.user_id')) return const DataException('Akun ini sudah terhubung ke penghuni aktif lain.');
      return const DataException('Kamar ini sudah ditempati penghuni aktif. Pilih kamar kosong.');
    }
    return friendlyDbError(e);
  }
}
