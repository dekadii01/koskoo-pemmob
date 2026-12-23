import 'package:sqflite/sqflite.dart';
import '../utils/clock.dart';
import 'app_exception.dart';
import 'db_helper.dart';

/// Periode [mulai, selesai): check-out dan check-in berikutnya boleh pada hari sama.
class Availability {
  Availability._();
  static String get predicate => '''
    NOT EXISTS (SELECT 1 FROM penghuni ph WHERE ph.kamar_id = km.id
      AND ph.id <> ? AND ph.tanggal_keluar IS NULL
      AND NOT ($sqlExitPlannedBy AND ? > '${Clock.today()}'))
    AND NOT EXISTS (SELECT 1 FROM pengajuan pj WHERE pj.kamar_id = km.id
      AND pj.id <> ? AND pj.status = 'diterima' AND pj.penghuni_id IS NULL
      AND pj.rencana_masuk < ? AND COALESCE(pj.akhir_sewa, '9999-12-31') > ?)
  ''';

  static void validate(String start, String end) {
    if (Clock.parseDate(start) == null || Clock.parseDate(end) == null || end.compareTo(start) <= 0) {
      throw const DataException('Pilih periode sewa yang valid.');
    }
  }

  static List<Object?> args(String start, String end, {int exceptRequest = -1, int exceptResident = -1}) =>
    [exceptResident, start, start, exceptRequest, end, start];

  static Future<void> ensureIn(DatabaseExecutor txn, int roomId, String start, String end,
      {int exceptRequest = -1, int exceptResident = -1}) async {
    validate(start, end);
    final rows = await txn.rawQuery('SELECT km.id FROM kamar km WHERE km.id = ? AND $predicate',
      [roomId, ...args(start, end, exceptRequest: exceptRequest, exceptResident: exceptResident)]);
    if (rows.isEmpty) throw const DataException('Kamar tidak tersedia selama periode ini. Pilih tanggal atau kamar lain.');
  }
}
