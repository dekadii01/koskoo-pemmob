import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/password.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';
import 'penghuni_dao.dart';

/// Ringkasan dashboard admin (ADM-1).
class AdminStats {
  const AdminStats({
    required this.total,
    required this.pencari,
    required this.pemilik,
    required this.admin,
    required this.active,
    required this.kos,
    required this.approvedOwners,
    required this.pendingOwners,
  });
  final int total;
  final int pencari;
  final int pemilik;
  final int admin;
  final int active;
  final int kos;
  final int approvedOwners;
  final int pendingOwners;
}

class UserDao {
  UserDao(this.db);
  final Database db;

  Future<AppUser?> findById(int id) async {
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  // ---------------------------------------------------------------- Auth

  /// Registrasi pencari/pemilik (AUTH-1, AUTH-2, AUTH-3, AUTH-4).
  Future<AppUser> register({
    required String nama,
    required String email,
    required String password,
    required String role,
  }) async {
    final error = V.name(nama) ?? V.email(email) ?? V.password(password);
    if (error != null) throw DataException(error);
    if (role != Role.pencari && role != Role.pemilik) {
      throw const DataException('Registrasi hanya untuk pencari atau pemilik kos.');
    }
    final normalized = V.normalizeEmail(email);
    final salt = PasswordHasher.newSalt();
    try {
      final id = await db.insert('users', {
        'nama': nama.trim(),
        'email': normalized,
        'password_hash': PasswordHasher.hash(password, salt),
        'salt': salt,
        'role': role,
        'status_aktif': 'aktif',
        'status_verifikasi': role == Role.pemilik ? Verification.pending : null,
        'dibuat_pada': Clock.today(),
      });
      return (await findById(id))!;
    } catch (e) {
      throw friendlyDbError(e, unique: 'Email sudah terdaftar. Gunakan email lain atau masuk.');
    }
  }

  /// Login dengan email ternormalisasi; akun nonaktif ditolak (AUTH-11).
  Future<AppUser> login(String email, String password) async {
    final rows = await db.query('users', where: 'email = ?', whereArgs: [V.normalizeEmail(email)], limit: 1);
    if (rows.isEmpty) throw const DataException('Email atau password salah.');
    final row = rows.first;
    if (!PasswordHasher.verify(password, row['salt'] as String, row['password_hash'] as String)) {
      throw const DataException('Email atau password salah.');
    }
    final user = AppUser.fromMap(row);
    if (!user.isActive) {
      throw const DataException('Akun ini sedang dinonaktifkan. Hubungi admin Koswata.');
    }
    return user;
  }

  // ------------------------------------------------------- Pemilik helper

  /// Mencari akun pencari lewat email lengkap untuk dihubungkan ke penghuni
  /// (PNG-5). Pemilik tidak menerima daftar akun, sehingga harus mengetahui
  /// email penghuninya.
  Future<AppUser> findLinkable(int actorId, String email, {int? exceptPenghuniId}) async {
    await requireActor(db, actorId, roles: {Role.pemilik});
    final error = V.email(email);
    if (error != null) throw DataException(error);
    final rows = await db.query('users',
        columns: ['id'],
        where: "email = ? AND role = 'pencari' AND status_aktif = 'aktif'",
        whereArgs: [V.normalizeEmail(email)],
        limit: 1);
    if (rows.isEmpty) {
      throw const DataException('Tidak ada akun pencari aktif dengan email ini. Periksa penulisannya.');
    }
    final id = rows.first['id'] as int;
    // Akun yang dilepas di form lalu dicari lagi masih tertaut ke penghuni ini.
    final same = await db.query('penghuni', columns: ['id'],
        where: 'id = ? AND user_id = ?', whereArgs: [exceptPenghuniId ?? -1, id], limit: 1);
    if (same.isEmpty) await PenghuniDao.ensureLinkable(db, id, exceptPenghuniId: exceptPenghuniId);
    return (await findById(id))!;
  }

  // ---------------------------------------------------------------- Admin

  Future<AdminStats> adminStats(int actorId) async {
    await requireActor(db, actorId, roles: {Role.admin});
    final row = (await db.rawQuery('''
      SELECT
        COUNT(*) AS total,
        SUM(role = 'pencari') AS pencari,
        SUM(role = 'pemilik') AS pemilik,
        SUM(role = 'admin') AS admin,
        SUM(status_aktif = 'aktif') AS active,
        SUM(role = 'pemilik' AND status_verifikasi = 'approved') AS approved,
        SUM(role = 'pemilik' AND status_verifikasi = 'pending') AS pending,
        (SELECT COUNT(*) FROM kos) AS kos
      FROM users
    ''')).first;
    int v(String k) => (row[k] as int?) ?? 0;
    return AdminStats(
      total: v('total'),
      pencari: v('pencari'),
      pemilik: v('pemilik'),
      admin: v('admin'),
      active: v('active'),
      kos: v('kos'),
      approvedOwners: v('approved'),
      pendingOwners: v('pending'),
    );
  }

  /// Seluruh user dengan jumlah kos dan status tautan penghuni (ADM-3).
  Future<List<UserSummary>> listForAdmin(int actorId) async {
    await requireActor(db, actorId, roles: {Role.admin});
    final rows = await db.rawQuery('''
      SELECT u.*,
        (SELECT COUNT(*) FROM kos k WHERE k.owner_id = u.id) AS kos_count,
        EXISTS (SELECT 1 FROM penghuni ph WHERE ph.user_id = u.id AND ph.tanggal_keluar IS NULL) AS linked,
        (SELECT COUNT(*) FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
          WHERE k.owner_id = u.id AND ph.tanggal_keluar IS NULL) AS active_residents,
        (SELECT COUNT(*) FROM pengajuan pj JOIN kamar km ON km.id = pj.kamar_id JOIN kos k ON k.id = km.kos_id
          WHERE k.owner_id = u.id AND pj.status = 'diterima' AND pj.penghuni_id IS NULL) AS reservations
      FROM users u
      ORDER BY u.nama COLLATE NOCASE
    ''');
    return rows
        .map((r) => UserSummary(
              user: AppUser.fromMap(r),
              kosCount: (r['kos_count'] as int?) ?? 0,
              linkedActive: ((r['linked'] as int?) ?? 0) == 1,
              activeResidents: (r['active_residents'] as int?) ?? 0,
              reservations: (r['reservations'] as int?) ?? 0,
            ))
        .toList();
  }

  /// Aktif/nonaktifkan akun; tidak mengubah status verifikasi (ADM-3, ADM-6).
  Future<void> setActive(int actorId, int userId, bool active) async {
    await db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.admin});
      final target = await _userIn(txn, userId);
      if (target.isAdmin) throw const DataException('Akun Super Admin dilindungi dan tidak dapat dinonaktifkan.');
      await txn.update('users', {'status_aktif': active ? 'aktif' : 'nonaktif'}, where: 'id = ?', whereArgs: [userId]);
    });
  }

  /// Hapus user dengan guard relasi (ADM-5, ADM-6, aturan 12).
  ///
  /// - Admin tidak dapat dihapus.
  /// - User yang masih memiliki kos ditolak.
  /// - Pencari dengan reservasi yang sudah dikonfirmasi ditolak.
  /// - Akun pencari: tautan penghuni dilepas (user_id = NULL), favorit & ulasan
  ///   dihapus dalam transaksi; penghuni, pembayaran, barang tetap ada.
  Future<void> deleteUser(int actorId, int userId) async {
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.admin});
      final target = await _userIn(txn, userId);
      if (target.isAdmin || target.id == actor.id) {
        throw const DataException('Akun Super Admin dilindungi dan tidak dapat dihapus.');
      }
      final kosCount = Sqflite.firstIntValue(
              await txn.rawQuery('SELECT COUNT(*) FROM kos WHERE owner_id = ?', [userId])) ??
          0;
      if (kosCount > 0) {
        throw DataException('Akun masih memiliki $kosCount kos sehingga tidak dapat dihapus.');
      }
      final reserved = await txn.query('pengajuan', columns: ['id'],
          where: "user_id = ? AND status = 'diterima' AND penghuni_id IS NULL", whereArgs: [userId], limit: 1);
      if (reserved.isNotEmpty) {
        throw const DataException('Akun memiliki reservasi yang sudah dikonfirmasi pemilik. Batalkan reservasinya sebelum menghapus akun.');
      }
      await txn.update('penghuni', {'user_id': null}, where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('favorit', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('ulasan', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('pengajuan', where: 'user_id = ?', whereArgs: [userId]);
      await txn.delete('users', where: 'id = ?', whereArgs: [userId]);
    });
  }

  /// Keputusan verifikasi pemilik pending (ADM-2).
  Future<void> decideOwner(int actorId, int ownerId, {required bool approve, String? note}) async {
    await db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.admin});
      final target = await _userIn(txn, ownerId);
      if (!target.isPemilik) throw const DataException('Akun ini bukan pemilik kos.');
      if (target.statusVerifikasi != Verification.pending) {
        throw const DataException('Pengajuan ini sudah ditinjau.');
      }
      final cleanNote = (note ?? '').trim();
      if (cleanNote.length > 240) throw const DataException('Catatan penolakan maksimal 240 karakter.');
      await txn.update(
        'users',
        {
          'status_verifikasi': approve ? Verification.approved : Verification.rejected,
          'catatan_penolakan': approve || cleanNote.isEmpty ? null : cleanNote,
          'diverifikasi_pada': Clock.today(),
        },
        where: 'id = ?',
        whereArgs: [ownerId],
      );
    });
  }

  /// Mengembalikan pemilik yang ditolak ke antrean verifikasi. Catatan
  /// penolakan lama dihapus karena keputusan baru akan menggantikannya.
  Future<void> reopenOwner(int actorId, int ownerId) async {
    await db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.admin});
      final target = await _userIn(txn, ownerId);
      if (!target.isPemilik || target.statusVerifikasi != Verification.rejected) {
        throw const DataException('Tinjau ulang hanya untuk pemilik yang ditolak.');
      }
      await txn.update('users',
          {'status_verifikasi': Verification.pending, 'catatan_penolakan': null, 'diverifikasi_pada': null},
          where: 'id = ?', whereArgs: [ownerId]);
    });
  }

  Future<AppUser> _userIn(DatabaseExecutor txn, int id) async {
    final rows = await txn.query('users', where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) throw const DataException('Akun tidak ditemukan atau sudah dihapus.');
    return AppUser.fromMap(rows.first);
  }
}
