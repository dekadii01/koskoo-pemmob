import 'package:sqflite/sqflite.dart';

import '../models/user.dart';
import 'app_exception.dart';
import 'db_helper.dart';

/// Favorit milik akun pencari (CRI-6). Tamu diminta login di lapisan UI;
/// DAO tetap menolak aktor yang tidak valid.
class FavoritDao {
  FavoritDao(this.db);
  final Database db;

  Future<Set<int>> kosIds(int userId) async {
    final rows = await db.query('favorit', columns: ['kos_id'], where: 'user_id = ?', whereArgs: [userId]);
    return rows.map((r) => r['kos_id'] as int).toSet();
  }

  /// Menambah/menghapus favorit. Mengembalikan true jika kini tersimpan.
  Future<bool> toggle(int actorId, int kosId) async {
    return db.transaction((txn) async {
      await requireActor(txn, actorId, roles: {Role.pencari});
      final existing = await txn.query('favorit',
          where: 'user_id = ? AND kos_id = ?', whereArgs: [actorId, kosId], limit: 1);
      if (existing.isNotEmpty) {
        await txn.delete('favorit', where: 'user_id = ? AND kos_id = ?', whereArgs: [actorId, kosId]);
        return false;
      }
      final kos = await txn.query('kos', columns: ['id'], where: 'id = ?', whereArgs: [kosId], limit: 1);
      if (kos.isEmpty) throw const DataException('Kos ini sudah tidak tersedia.');
      try {
        await txn.insert('favorit', {'user_id': actorId, 'kos_id': kosId},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      } catch (e) {
        throw friendlyDbError(e);
      }
      return true;
    });
  }
}
