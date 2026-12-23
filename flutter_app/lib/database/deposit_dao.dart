import 'package:sqflite/sqflite.dart';
import '../models/user.dart';
import 'app_exception.dart';
import 'db_helper.dart';

class DepositRecord {
  DepositRecord(Map<String, Object?> m)
      : id = m['id'] as int, wajib = m['deposit_wajib'] as int,
        diterima = m['deposit_diterima'] as int, dikembalikan = m['deposit_dikembalikan'] as int,
        nama = m['nama'] as String, kos = m['kos_nama'] as String,
        kamar = m['nomor'] as String, catatan = (m['deposit_catatan'] as String?) ?? '',
        keluar = m['tanggal_keluar'] as String?;
  final int id, wajib, diterima, dikembalikan;
  final String nama, kos, kamar, catatan;
  final String? keluar;
}

class DepositDao {
  DepositDao(this.db);
  final Database db;
  Future<List<DepositRecord>> list(int actorId, {bool owner = false}) async {
    final actor = await requireActor(db, actorId, roles: {owner ? Role.pemilik : Role.pencari});
    final rows = await db.rawQuery('''SELECT ph.*, k.nama AS kos_nama, km.nomor
      FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
      WHERE ${owner ? 'k.owner_id' : 'ph.user_id'} = ? AND ph.deposit_wajib > 0
      ORDER BY ph.id DESC''', [actor.id]);
    return rows.map(DepositRecord.new).toList();
  }

  Future<void> update(int actorId, int residentId, int received, int refunded, String note) async {
    if (received < 0 || refunded < 0 || refunded > received || note.trim().length > 300) {
      throw const DataException('Isi total deposit dan pengembalian yang valid. Pengembalian tidak boleh melebihi deposit diterima; catatan maksimal 300 karakter.');
    }
    await db.transaction((txn) async {
      final actor = await requireActor(txn, actorId, roles: {Role.pemilik});
      final rows = await txn.rawQuery('''SELECT ph.deposit_wajib FROM penghuni ph
        JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
        WHERE ph.id = ? AND k.owner_id = ?''', [residentId, actor.id]);
      if (rows.isEmpty) throw const AccessDenied('Deposit tidak tersedia untuk akunmu.');
      if (received > (rows.first['deposit_wajib'] as int)) throw const DataException('Deposit diterima melebihi deposit yang disepakati.');
      await txn.update('penghuni', {'deposit_diterima': received,
        'deposit_dikembalikan': refunded, 'deposit_catatan': note.trim()}, where: 'id = ?', whereArgs: [residentId]);
    });
  }
}
