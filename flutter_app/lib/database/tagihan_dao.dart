import 'package:sqflite/sqflite.dart';
import '../models/tagihan.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import 'app_exception.dart';
import 'db_helper.dart';

/// Tagihan menyimpan harga dan periode; pembayaran hanya mencatat uang diterima.
class TagihanDao {
  TagihanDao(this.db);
  final Database db;

  static const select = '''
    SELECT t.*, ph.nama, ph.tanggal_keluar AS penghuni_keluar, k.id AS kos_id, k.nama AS kos_nama,
      t.kamar_nomor, COALESCE(pb.jumlah, 0) AS dibayar, pb.id AS pembayaran_id
    FROM tagihan t JOIN penghuni ph ON ph.id = t.penghuni_id
    JOIN kamar km ON km.id = ph.kamar_id JOIN kos k ON k.id = km.kos_id
    LEFT JOIN pembayaran pb ON pb.penghuni_id = t.penghuni_id AND pb.bulan = t.bulan
  ''';

  /// Kontrak tetap memiliki tagihan yang dibuat atomik saat check-in dan
  /// persetujuan perpanjangan. Sinkronisasi hanya membuat bulan kalender untuk
  /// hunian lama/manual tanpa akhir kontrak, sehingga harga tambahan tidak tertimpa.
  static Future<void> syncIn(DatabaseExecutor txn) async {
    final people = await txn.rawQuery('''SELECT ph.*, km.harga, km.nomor
      FROM penghuni ph JOIN kamar km ON km.id = ph.kamar_id WHERE ph.akhir_sewa IS NULL''');
    final existing = {
      for (final t in await txn.rawQuery('''SELECT t.penghuni_id, t.bulan FROM tagihan t
        JOIN penghuni ph ON ph.id = t.penghuni_id WHERE ph.akhir_sewa IS NULL'''))
        (t['penghuni_id'], t['bulan']),
    };
    // Hanya bulan yang belum ada yang ditulis, jadi pemanggilan berulang dari
    // beberapa halaman hanya membaca.
    final batch = txn.batch();
    for (final p in people) {
      final actualStart = p['tanggal_masuk'] as String;
      final start = (p['kontrak_mulai'] as String?) ?? actualStart;
      final keluar = p['tanggal_keluar'] as String?;
      final price = (p['harga_sewa'] as int?) ?? (p['harga'] as int);
      final id = p['id'] as int;
      final billingStart = (p['tagihan_mulai'] as String?) ?? Clock.currentMonth();
      var limit = Clock.dayOffset(Clock.today(), 1);
      if (keluar != null && keluar.compareTo(limit) < 0) limit = keluar;
      for (var i = 0; ; i++) {
        final from = '${Clock.monthOffset(billingStart, i)}-01';
        if (from.compareTo(limit) >= 0) break;
        // Rentang dimulai sejak migrasi/pencatatan agar tidak mengarang
        // tunggakan lama; bulan yang terlewat saat aplikasi ditutup tetap dibuat.
        final next = '${Clock.monthOffset(from.substring(0, 7), 1)}-01';
        if (next.compareTo(start) <= 0) continue; // seluruh bulan sebelum masuk
        if (existing.contains((id, from.substring(0, 7)))) continue;
        batch.rawInsert('''INSERT OR IGNORE INTO tagihan
          (penghuni_id, bulan, mulai, selesai, jatuh_tempo, jumlah, kamar_nomor)
          VALUES (?, ?, ?, ?, ?, ?, ?)''', [id, from.substring(0, 7),
          from.compareTo(start) < 0 ? start : from,
          next,
          from.compareTo(start) < 0 ? start : from, price, p['nomor']]);
      }
    }
    await batch.commit(noResult: true);
    // Check-out tidak menghapus tagihan yang sudah dibayar atau periode terpakai.
    await txn.rawDelete('''DELETE FROM tagihan
      WHERE EXISTS (SELECT 1 FROM penghuni ph WHERE ph.id = tagihan.penghuni_id
          AND ph.tanggal_keluar IS NOT NULL AND tagihan.mulai >= ph.tanggal_keluar)
        AND NOT EXISTS (SELECT 1 FROM pembayaran pb
          WHERE pb.penghuni_id = tagihan.penghuni_id AND pb.bulan = tagihan.bulan)''');
    // Pembayaran lama dipertahankan sebagai periode historis yang sudah dibayar.
    await txn.execute('''INSERT OR IGNORE INTO tagihan
      (penghuni_id, bulan, mulai, selesai, jatuh_tempo, jumlah, kamar_nomor)
      SELECT pb.penghuni_id, pb.bulan, pb.bulan || '-01',
        date(pb.bulan || '-01', '+1 month'), pb.bulan || '-01',
        pb.jumlah, pb.nomor_kamar_snapshot FROM pembayaran pb
      WHERE NOT EXISTS (SELECT 1 FROM tagihan t WHERE t.penghuni_id = pb.penghuni_id AND t.bulan = pb.bulan)''');
  }

  /// Menyesuaikan tagihan hunian bulanan setelah tanggal masuk dikoreksi.
  /// Periode yang seluruhnya sebelum tanggal baru dihapus bila belum dibayar;
  /// bila sudah dibayar, koreksinya ditolak.
  static Future<void> shiftStartIn(DatabaseExecutor txn, int penghuniId, String masuk) async {
    final bills = await txn.rawQuery('''SELECT t.*, pb.id AS pembayaran_id FROM tagihan t
      LEFT JOIN pembayaran pb ON pb.penghuni_id = t.penghuni_id AND pb.bulan = t.bulan
      WHERE t.penghuni_id = ?''', [penghuniId]);
    for (final bill in bills) {
      if ((bill['selesai'] as String).compareTo(masuk) <= 0) {
        if (bill['pembayaran_id'] != null) {
          throw const DataException('Sudah ada pembayaran untuk periode sebelum tanggal masuk baru. Hapus atau ubah catatan pembayarannya dahulu.');
        }
        await txn.delete('tagihan', where: 'id = ?', whereArgs: [bill['id']]);
        continue;
      }
      final first = '${bill['bulan']}-01';
      final start = first.compareTo(masuk) < 0 ? masuk : first;
      if (start != bill['mulai']) {
        await txn.update('tagihan', {'mulai': start, 'jatuh_tempo': start}, where: 'id = ?', whereArgs: [bill['id']]);
      }
    }
  }

  Future<List<Tagihan>> list(int actorId, {bool owner = false, String? month}) => db.transaction((txn) async {
    final actor = await requireActor(txn, actorId, roles: {owner ? Role.pemilik : Role.pencari});
    await syncIn(txn);
    final rows = await txn.rawQuery('''$select
      WHERE ${owner ? 'k.owner_id' : 'ph.user_id'} = ?
      ${month == null ? '' : 'AND t.bulan = ?'}
      ORDER BY t.mulai DESC, ph.nama COLLATE NOCASE''', [actor.id, ?month]);
    return rows.map(Tagihan.fromMap).toList();
  });
}
