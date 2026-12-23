import 'package:sqflite/sqflite.dart';

import '../models/ulasan.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/validators.dart';
import 'app_exception.dart';
import 'db_helper.dart';

/// Ulasan & rating (ULS-1..5, ADM-7). Rata-rata selalu dihitung dari tabel.
class UlasanDao {
  UlasanDao(this.db);
  final Database db;

  static const _select = '''
    SELECT ul.*, u.nama AS user_nama, k.nama AS kos_nama,
      (o.status_aktif = 'aktif' AND o.status_verifikasi = 'approved') AS kos_publik
    FROM ulasan ul JOIN users u ON u.id = ul.user_id JOIN kos k ON k.id = ul.kos_id
    JOIN users o ON o.id = k.owner_id
  ''';

  Future<List<Ulasan>> forKos(int kosId) async {
    final rows = await db.rawQuery('$_select WHERE ul.kos_id = ? ORDER BY ul.dibuat_pada DESC, ul.id DESC', [kosId]);
    return rows.map(Ulasan.fromMap).toList();
  }

  Future<List<Ulasan>> mine(int userId) async {
    final rows = await db.rawQuery('$_select WHERE ul.user_id = ? ORDER BY ul.dibuat_pada DESC', [userId]);
    return rows.map(Ulasan.fromMap).toList();
  }

  /// Tulis atau ubah ulasan sendiri. Satu akun satu ulasan per kos; pemilik
  /// tidak dapat mengulas kosnya sendiri.
  Future<bool> save(int actorId, int kosId, int rating, String komentar) async {
    final error = V.rating(rating) ?? V.reviewComment(komentar);
    if (error != null) throw DataException(error);
    return db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pencari});
      final kos = await txn.query('kos', columns: ['owner_id'], where: 'id = ?', whereArgs: [kosId], limit: 1);
      if (kos.isEmpty) throw const DataException('Kos ini sudah tidak tersedia.');
      if (kos.first['owner_id'] == actor.id) {
        throw const DataException('Pemilik tidak dapat mengulas kosnya sendiri.');
      }
      final existing = await txn.query('ulasan',
          columns: ['id'], where: 'user_id = ? AND kos_id = ?', whereArgs: [actor.id, kosId], limit: 1);
      final values = {'rating': rating, 'komentar': komentar.trim()};
      try {
        if (existing.isNotEmpty) {
          await txn.update('ulasan', values, where: 'id = ?', whereArgs: [existing.first['id']]);
          return false;
        }
        await txn.insert('ulasan', {...values, 'dibuat_pada': Clock.today(), 'user_id': actor.id, 'kos_id': kosId});
        return true;
      } catch (e) {
        throw friendlyDbError(e, unique: 'Kamu sudah mengulas kos ini. Ubah ulasan yang ada.');
      }
    });
  }

  Future<void> deleteOwn(int actorId, int kosId) async {
    await db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.pencari});
      await txn.delete('ulasan', where: 'user_id = ? AND kos_id = ?', whereArgs: [actorId, kosId]);
    });
  }

  /// Moderasi oleh admin (ADM-7).
  Future<void> adminDelete(int actorId, int ulasanId) async {
    await db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.admin});
      final count = await txn.delete('ulasan', where: 'id = ?', whereArgs: [ulasanId]);
      if (count == 0) throw const DataException('Ulasan tidak lagi tersedia.');
    });
  }
}
