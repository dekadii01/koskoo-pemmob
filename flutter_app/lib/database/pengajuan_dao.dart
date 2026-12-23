import 'package:sqflite/sqflite.dart';

import '../models/pengajuan.dart';
import '../models/user.dart';
import '../models/biaya_sewa.dart';
import '../utils/clock.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'availability.dart';

/// Data form pengajuan sewa dari pencari.
class PengajuanInput {
  const PengajuanInput({
    required this.nama,
    required this.noHp,
    required this.asal,
    required this.rencanaMasuk,
    this.durasiBulan = 1,
    this.catatan,
    this.expectedMonthly,
    this.expectedCosts,
  });
  final String nama;
  final String noHp;
  final String asal;
  final String rencanaMasuk;
  final int durasiBulan;
  String get akhirSewa => Clock.addMonths(rencanaMasuk, durasiBulan);
  final String? catatan;
  final int? expectedMonthly;
  final BiayaSewa? expectedCosts;

  /// Batas rencana masuk: hari ini sampai 90 hari ke depan (WITA).
  static String get latestDate => Clock.dayOffset(Clock.today(), 90);

  static String? validateDate(String? value) {
    if (value == null || Clock.parseDate(value) == null) return 'Pilih rencana tanggal masuk.';
    if (value.compareTo(Clock.today()) < 0) return 'Rencana masuk tidak boleh sebelum hari ini.';
    if (value.compareTo(latestDate) > 0) return 'Rencana masuk maksimal 90 hari dari hari ini.';
    return null;
  }

  void validate() {
    final error = V.requiredText(nama, 'Nama lengkap', max: 80) ??
        V.phone(noHp) ??
        V.requiredText(asal, 'Asal', max: 80) ??
        validateDate(rencanaMasuk);
    if (error != null) throw DataException(error);
    if (durasiBulan < 1 || durasiBulan > 12) throw const DataException('Durasi sewa harus 1–12 bulan.');
    if ((catatan ?? '').trim().length > 300) throw const DataException('Catatan maksimal 300 karakter.');
  }
}

/// Persetujuan menahan kamar. Check-in membuat penghuni dan tagihan dalam
/// satu transaksi. Pembayaran tetap dicatat terpisah oleh pemilik.
class PengajuanDao {
  PengajuanDao(this.db);
  final Database db;

  static const _select = '''
    SELECT pj.*, k.id AS kos_id, k.nama AS kos_nama, km.nomor AS kamar_nomor, COALESCE(pj.harga_sewa, km.harga) AS harga,
      u.email AS user_email,
      EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id AND ph.tanggal_keluar IS NULL) AS kamar_terisi
    FROM pengajuan pj
    JOIN kamar km ON km.id = pj.kamar_id
    JOIN kos k ON k.id = km.kos_id
    JOIN users u ON u.id = pj.user_id
  ''';

  // ------------------------------------------------------------- Pencari

  /// Pengajuan mengikuti periode, komitmen reservasi, serta jadwal keluar
  /// yang disetujui. Akun dengan hunian aktif harus memiliki jadwal keluar
  /// sebelum mulai sewa berikutnya. Check-in tetap mensyaratkan kamar kosong.
  Future<int> create(int actorId, int kamarId, PengajuanInput input) async {
    input.validate();
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pencari});
      final linked = await txn.rawQuery(
          '''SELECT 1 FROM penghuni ph WHERE ph.user_id = ? AND ph.tanggal_keluar IS NULL
            AND NOT $sqlExitPlannedBy LIMIT 1''', [actor.id, input.rencanaMasuk]);
      if (linked.isNotEmpty) {
        throw const DataException('Akunmu sudah terhubung sebagai penghuni aktif, sehingga belum bisa mengajukan kamar lain.');
      }
      final pending = await txn.query('pengajuan',
          where: "user_id = ? AND (status = 'menunggu' OR (status = 'diterima' AND penghuni_id IS NULL))", whereArgs: [actor.id], limit: 1);
      if (pending.isNotEmpty) {
        throw const DataException('Kamu masih punya pengajuan atau reservasi aktif. Batalkan dulu dari Kos Saya.');
      }
      final room = await txn.rawQuery('''
        SELECT km.id, km.harga, km.deposit, km.listrik, km.air, k.owner_id,
          (u.status_aktif = 'aktif' AND u.status_verifikasi = 'approved') AS is_public
        FROM kamar km JOIN kos k ON k.id = km.kos_id JOIN users u ON u.id = k.owner_id
        WHERE km.id = ?
      ''', [kamarId]);
      if (room.isEmpty || room.first['is_public'] != 1) {
        throw const DataException('Kamar ini sudah tidak tersedia.');
      }
      final costs = input.expectedCosts;
      if ((input.expectedMonthly != null && input.expectedMonthly != room.first['harga']) ||
          (costs != null && (costs.deposit != room.first['deposit'] || costs.listrik != room.first['listrik'] || costs.air != room.first['air']))) {
        throw const DataException('Harga atau rincian biaya berubah. Tutup form dan muat ulang detail kamar sebelum mengajukan.');
      }
      await Availability.ensureIn(txn, kamarId, input.rencanaMasuk, input.akhirSewa);
      try {
        return await txn.insert('pengajuan', {
          'user_id': actor.id,
          'kamar_id': kamarId,
          'nama': input.nama.trim(),
          'no_hp': V.normalizePhone(input.noHp),
          'asal': input.asal.trim(),
          'rencana_masuk': input.rencanaMasuk,
          'durasi_bulan': input.durasiBulan,
          'akhir_sewa': input.akhirSewa,
          'harga_sewa': room.first['harga'],
          'deposit': room.first['deposit'], 'listrik': room.first['listrik'], 'air': room.first['air'],
          'catatan': (input.catatan ?? '').trim().isEmpty ? null : input.catatan!.trim(),
          'status': PengajuanStatus.menunggu,
          'dibuat_pada': Clock.today(),
        });
      } catch (e) {
        throw friendlyDbError(e, unique: 'Kamu masih punya pengajuan yang menunggu.');
      }
    });
  }

  /// Riwayat pengajuan milik akun pencari (terbaru dulu).
  Future<List<Pengajuan>> mine(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pencari});
    final rows = await db.rawQuery('$_select WHERE pj.user_id = ? ORDER BY pj.id DESC', [actor.id]);
    return rows.map(Pengajuan.fromMap).toList();
  }

  /// Pencari membatalkan pengajuan atau reservasi sebelum check-in.
  Future<void> cancel(int actorId, int id, {String reason = 'Dibatalkan oleh pencari.'}) async {
    _validateCancellation(reason);
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pencari});
      final count = await txn.update(
        'pengajuan',
        {'status': PengajuanStatus.dibatalkan, 'diputuskan_pada': Clock.today(), 'alasan_batal': reason.trim()},
        where: "id = ? AND user_id = ? AND (status = 'menunggu' OR (status = 'diterima' AND penghuni_id IS NULL))",
        whereArgs: [id, actor.id],
      );
      if (count == 0) throw const DataException('Pengajuan ini sudah tidak dapat dibatalkan.');
    });
  }

  // ------------------------------------------------------------- Pemilik

  /// Pengajuan untuk kamar di kos milik pemilik (scope `kos.owner_id`).
  Future<List<Pengajuan>> listForOwner(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    final rows = await db.rawQuery(
        '$_select WHERE k.owner_id = ? ORDER BY (pj.status = \'menunggu\') DESC, pj.id DESC', [actor.id]);
    return rows.map(Pengajuan.fromMap).toList();
  }

  Future<int> pendingCount(int actorId) async {
    final actor = await requireActor(db, actorId, roles: {Role.pemilik});
    return Sqflite.firstIntValue(await db.rawQuery('''
          SELECT COUNT(*) FROM pengajuan pj JOIN kamar km ON km.id = pj.kamar_id JOIN kos k ON k.id = km.kos_id
          WHERE k.owner_id = ? AND pj.status = 'menunggu'
        ''', [actor.id])) ??
        0;
  }

  static Future<Pengajuan> _ownedIn(DatabaseExecutor txn, int ownerId, int id) async {
    final rows = await txn.rawQuery('$_select WHERE pj.id = ? AND k.owner_id = ?', [id, ownerId]);
    if (rows.isEmpty) throw const AccessDenied('Pengajuan tidak tersedia untuk akunmu.');
    return Pengajuan.fromMap(rows.first);
  }

  /// Konfirmasi reservasi hanya menahan kamar; belum membuat penghuni.
  /// Parameter tanggal harus sama dengan periode yang diajukan pencari.
  Future<int> accept(int actorId, int id, String tanggalMasuk) async {
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final item = await _ownedIn(txn, actor.id, id);
      if (!item.isPending) throw const DataException('Pengajuan ini sudah diputuskan.');
      if (tanggalMasuk != item.rencanaMasuk) throw const DataException('Periode harus sesuai pengajuan pencari.');
      if (item.rencanaMasuk.compareTo(Clock.today()) < 0) {
        throw const DataException('Tanggal mulai sudah lewat. Minta pencari membuat pengajuan baru.');
      }
      final owner = await txn.query('users', where: 'id = ?', whereArgs: [actor.id]);
      if (owner.first['status_verifikasi'] != 'approved') throw const DataException('Verifikasi pemilik harus disetujui dahulu.');
      await requireActiveSeeker(txn, item.userId);
      await Availability.ensureIn(txn, item.kamarId, item.rencanaMasuk, item.akhirSewa!, exceptRequest: id);
      final active = await txn.rawQuery('''SELECT 1 FROM penghuni ph WHERE ph.user_id = ? AND ph.tanggal_keluar IS NULL
        AND NOT $sqlExitPlannedBy''', [item.userId, item.rencanaMasuk]);
      if (active.isNotEmpty) throw const DataException('Pencari belum memiliki jadwal keluar yang disetujui dari hunian aktifnya.');
      await txn.update('pengajuan', {'status': PengajuanStatus.diterima, 'diputuskan_pada': Clock.today()},
        where: 'id = ?', whereArgs: [id]);
      await txn.update('pengajuan', {'status': PengajuanStatus.ditolak,
        'alasan_tolak': 'Kamar sudah direservasi calon penghuni lain.', 'diputuskan_pada': Clock.today()},
        where: "kamar_id = ? AND status = 'menunggu' AND id <> ? AND rencana_masuk < ? AND akhir_sewa > ?",
        whereArgs: [item.kamarId, id, item.akhirSewa, item.rencanaMasuk]);
      return id;
    });
  }

  /// Check-in eksplisit pada hari masuk atau sesudahnya, sebelum akhir sewa.
  Future<int> checkIn(int actorId, int id) async {
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final item = await _ownedIn(txn, actor.id, id);
      if (!item.isReserved) throw const DataException('Reservasi tidak tersedia untuk check-in.');
      final today = Clock.today();
      if (today.compareTo(item.rencanaMasuk) < 0) throw const DataException('Check-in baru tersedia pada tanggal mulai sewa.');
      if (item.akhirSewa == null || today.compareTo(item.akhirSewa!) >= 0) throw const DataException('Periode sewa sudah berakhir. Batalkan reservasi dan ajukan periode baru.');
      await requireActiveSeeker(txn, item.userId);
      if (item.kamarTerisi) throw const DataException('Kamar sudah ditempati.');
      await Availability.ensureIn(txn, item.kamarId, item.rencanaMasuk, item.akhirSewa!, exceptRequest: id);
      final active = await txn.query('penghuni', where: 'user_id = ? AND tanggal_keluar IS NULL', whereArgs: [item.userId]);
      if (active.isNotEmpty) throw const DataException('Akun sudah terhubung ke hunian aktif.');
      final resident = await txn.insert('penghuni', {
        'kamar_id': item.kamarId, 'user_id': item.userId, 'nama': item.nama,
        'no_hp': item.noHp, 'asal': item.asal, 'tanggal_masuk': today,
        'akhir_sewa': item.akhirSewa, 'harga_sewa': item.harga,
        'kontrak_mulai': item.rencanaMasuk,
        'deposit_wajib': item.biaya.deposit,
      });
      await txn.update('pengajuan', {'penghuni_id': resident}, where: 'id = ?', whereArgs: [id]);
      // Tagihan tetap mengikuti periode kontrak, termasuk jika check-in terlambat.
      for (var i = 0; i < item.durasiBulan; i++) {
        final from = Clock.addMonths(item.rencanaMasuk, i);
        await txn.insert('tagihan', {'penghuni_id': resident, 'bulan': from.substring(0, 7),
          'mulai': from, 'selesai': Clock.addMonths(item.rencanaMasuk, i + 1),
          'jatuh_tempo': from, 'jumlah': item.harga, 'kamar_nomor': item.kamarNomor});
      }
      return resident;
    });
  }

  Future<void> cancelByOwner(int actorId, int id, {String reason = 'Dibatalkan oleh pemilik.', bool noShow = false}) async {
    _validateCancellation(reason);
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final item = await _ownedIn(txn, actor.id, id);
      if (!item.isReserved) throw const DataException('Hanya reservasi sebelum check-in yang dapat dibatalkan.');
      if (noShow && Clock.today().compareTo(item.rencanaMasuk) < 0) throw const DataException('Tidak datang baru bisa dicatat mulai tanggal masuk yang disepakati.');
      await txn.update('pengajuan', {'status': PengajuanStatus.dibatalkan, 'diputuskan_pada': Clock.today(), 'alasan_batal': reason.trim(), 'tidak_datang': noShow ? 1 : 0},
        where: 'id = ?', whereArgs: [id]);
    });
  }

  static void _validateCancellation(String reason) {
    if (reason.trim().isEmpty || reason.trim().length > 240) throw const DataException('Isi alasan pembatalan, maksimal 240 karakter.');
  }

  Future<void> reject(int actorId, int id, {String? alasan}) async {
    final reason = (alasan ?? '').trim();
    if (reason.length > 240) throw const DataException('Alasan penolakan maksimal 240 karakter.');
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final item = await _ownedIn(txn, actor.id, id);
      if (!item.isPending) throw const DataException('Pengajuan ini sudah diputuskan.');
      await txn.update(
        'pengajuan',
        {
          'status': PengajuanStatus.ditolak,
          'alasan_tolak': reason.isEmpty ? null : reason,
          'diputuskan_pada': Clock.today(),
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }
}
