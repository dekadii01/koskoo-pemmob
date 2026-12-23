// Upgrade dari skema v1 yang dibekukan sampai versi terbaru (AUDIT 2.2).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/utils/clock.dart';

import 'support/skema_v1.dart';

const _data = [
  "INSERT INTO users (id, nama, email, password_hash, salt, role, status_verifikasi, dibuat_pada) VALUES "
      "(1, 'Rani', 'rani@x.id', 'h', 's', 'pemilik', 'approved', '2026-01-01'), "
      "(2, 'Alya', 'alya@x.id', 'h', 's', 'pencari', NULL, '2026-01-01')",
  "INSERT INTO kos (id, owner_id, nama, alamat, kota, jenis, no_wa, latitude, longitude, dibuat_pada) "
      "VALUES (1, 1, 'Kos Teduh', 'Renon', 'Denpasar', 'Campur', '081234567801', -8.68, 115.23, '2026-01-01')",
  "INSERT INTO kamar (id, kos_id, nomor, tipe, harga) VALUES (1, 1, 'A1', 'AC', 1200000), (2, 1, 'A2', 'AC', 900000)",
  "INSERT INTO penghuni (id, kamar_id, user_id, nama, no_hp, asal, tanggal_masuk, tanggal_keluar) VALUES "
      "(1, 1, 2, 'Alya', '081200000001', 'Bali', '2026-10-01', NULL), "
      "(2, 2, NULL, 'Bima', '081200000002', 'Bali', '2026-08-01', '2026-10-31'), "
      "(3, 2, NULL, 'Citra', '081200000003', 'Bali', '2026-12-10', NULL)",
  "INSERT INTO pembayaran (penghuni_id, bulan, jumlah, tanggal_bayar, nomor_kamar_snapshot) VALUES "
      "(1, '2026-11', 1150000, '2026-11-02', 'A1'), (2, '2026-09', 900000, '2026-09-01', 'A2')",
  "INSERT INTO barang (penghuni_id, nama, kategori, jumlah, kondisi, tanggal_beli) VALUES (1, 'Laptop', 'Elektronik', 1, 'Baik', '2026-01-01')",
  'INSERT INTO favorit (user_id, kos_id) VALUES (2, 1)',
  "INSERT INTO ulasan (user_id, kos_id, rating, komentar, dibuat_pada) VALUES (2, 1, 5, 'Nyaman sekali.', '2026-11-01')",
];
const _tables = ['users', 'kos', 'kamar', 'penghuni', 'pembayaran', 'barang', 'favorit', 'ulasan'];

Future<Map<String, String>> _schema(Database db) async => {
      for (final r in await db.rawQuery("SELECT type, name, sql FROM sqlite_master WHERE sql IS NOT NULL AND name NOT LIKE 'sqlite_%'"))
        '${r['type']} ${r['name']}': (r['sql'] as String).replaceAll(RegExp(r'\s+'), ' '),
    };

void main() {
  sqfliteFfiInit();

  test('upgrade v1 menghasilkan skema yang sama dengan instalasi baru tanpa kehilangan data', () async {
    Clock.nowProvider = () => DateTime.utc(2026, 12, 16);
    final dir = await Directory.systemTemp.createTemp('koswata_v1_');
    addTearDown(() async {
      await AppDatabase.close();
      Clock.nowProvider = () => DateTime.now().toUtc();
      await dir.delete(recursive: true);
    });
    final path = '${dir.path}/lama.db';
    final old = await databaseFactoryFfi.openDatabase(path,
        options: OpenDatabaseOptions(
          version: 1,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, _) async {
            for (final sql in [...skemaV1, ..._data]) {
              await db.execute(sql);
            }
          },
        ));
    final before = {for (final t in _tables) t: await old.query(t, orderBy: 'id')};
    await old.close();

    final upgraded = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
    expect(await upgraded.db.getVersion(), AppDatabase.version);
    expect(await upgraded.db.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    expect((await upgraded.db.rawQuery('PRAGMA integrity_check')).single.values.single, 'ok');
    for (final table in _tables) {
      final after = await upgraded.db.query(table, orderBy: 'id');
      expect(after, hasLength(before[table]!.length), reason: table);
      for (final (i, row) in before[table]!.indexed) {
        for (final e in row.entries) {
          expect(after[i][e.key], e.value, reason: '$table.${e.key}');
        }
      }
    }
    // Pembayaran lama menjadi tagihan lunas; bulan berjalan hanya untuk hunian aktif.
    final bills = await upgraded.db.query('tagihan', orderBy: 'penghuni_id, bulan');
    expect([for (final b in bills) (b['penghuni_id'], b['bulan'], b['mulai'], b['jumlah'])], [
      (1, '2026-11', '2026-11-01', 1150000),
      (1, '2026-12', '2026-12-01', 1200000),
      (2, '2026-09', '2026-09-01', 900000),
      (3, '2026-12', '2026-12-10', 900000),
    ]);
    // Sinkronisasi yang dipakai aplikasi tidak menambah apa pun setelahnya.
    await upgraded.tagihan.list(1, owner: true);
    expect(await upgraded.db.query('tagihan'), hasLength(4));
    final upgradedSchema = await _schema(upgraded.db);
    await AppDatabase.close();

    final fresh = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    expect(upgradedSchema, await _schema(fresh.db));
  });
}
