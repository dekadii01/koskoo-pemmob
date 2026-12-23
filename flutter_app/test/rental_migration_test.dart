// Migrasi database v2, v3, dan v4 ke versi terbaru memakai file sementara.
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/seed_data.dart';
import 'package:temu_kos/utils/clock.dart';

void main() {
  test('ulang bulan mempertahankan hari asal dan menangani tahun kabisat', () {
    expect(Clock.addMonths('2028-01-31', 1), '2028-02-29');
    expect(Clock.addMonths('2028-01-31', 2), '2028-03-31');
    expect(Clock.addMonths('2026-12-31', 2), '2027-02-28');
  });

  test('migrasi v2 mempertahankan akun, penghuni, pembayaran, dan diterima lama', () async {
    sqfliteFfiInit();
    final directory = await Directory.systemTemp.createTemp('koswata_migration_');
    final path = '${directory.path}/legacy.db';
    Database? legacy;
    try {
      legacy = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(
        version: 2, onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await AppDatabase.createSchema(db);
          await SeedData.run(db);
        }));
      final peopleBefore = await legacy.query('penghuni');
      final paymentsBefore = await legacy.query('pembayaran');
      final usersBefore = await legacy.query('users');
      final linked = peopleBefore.firstWhere((p) => p['user_id'] != null);
      final requestId = await legacy.insert('pengajuan', {
        'user_id': linked['user_id'], 'kamar_id': linked['kamar_id'],
        'nama': linked['nama'], 'no_hp': linked['no_hp'], 'asal': linked['asal'],
        'rencana_masuk': linked['tanggal_masuk'], 'dibuat_pada': linked['tanggal_masuk'],
        'status': 'diterima', 'penghuni_id': linked['id'],
      });
      await legacy.close();
      legacy = null;
      final app = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      expect(await app.db.query('users'), usersBefore);
      expect(await app.db.query('pembayaran'), paymentsBefore);
      final peopleAfter = await app.db.query('penghuni');
      expect(peopleAfter.length, peopleBefore.length);
      expect(peopleAfter.map((p) => p['id']), peopleBefore.map((p) => p['id']));
      final requests = await app.pengajuan.mine(linked['user_id'] as int);
      expect(requests.firstWhere((p) => p.id == requestId).status, 'check_in');
      for (final payment in paymentsBefore) {
        final bill = (await app.db.query('tagihan', where: 'penghuni_id = ? AND bulan = ?',
          whereArgs: [payment['penghuni_id'], payment['bulan']])).single;
        expect(bill['jumlah'], payment['jumlah']);
      }
      await AppDatabase.close();
      final reopened = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      expect((await reopened.db.query('penghuni')).length, peopleBefore.length);
    } finally {
      await legacy?.close();
      await AppDatabase.close();
      await directory.delete(recursive: true);
    }
  });

  test('migrasi v3 ke versi terbaru mempertahankan tagihan dan kontrak', () async {
    sqfliteFfiInit();
    final directory = await Directory.systemTemp.createTemp('koswata_v3_migration_');
    final path = '${directory.path}/legacy.db';
    Database? legacy;
    try {
      legacy = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(
        version: 3, onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await AppDatabase.createSchema(db);
          await SeedData.run(db);
          await AppDatabase.upgradeRentalSchema(db);
        }));
      final users = await legacy.query('users');
      final people = await legacy.query('penghuni');
      final bills = await legacy.query('tagihan');
      final payments = await legacy.query('pembayaran');
      final requests = await legacy.query('pengajuan');
      await legacy.close();
      legacy = null;
      final app = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      expect(await app.db.getVersion(), AppDatabase.version);
      expect(await app.db.query('users'), users);
      for (final row in await app.db.query('penghuni')) {
        final previous = people.singleWhere((p) => p['id'] == row['id']);
        for (final entry in previous.entries) { expect(row[entry.key], entry.value); }
        expect(row['deposit_diterima'], 0);
      }
      expect(await app.db.query('tagihan'), bills);
      expect(await app.db.query('pembayaran'), payments);
      for (final row in await app.db.query('pengajuan')) {
        final previous = requests.singleWhere((p) => p['id'] == row['id']);
        for (final entry in previous.entries) { expect(row[entry.key], entry.value); }
      }
      expect(await app.db.query('sewa_lanjutan'), isEmpty);
      await AppDatabase.close();
      final reopened = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      expect(await reopened.db.query('tagihan'), bills);
      expect(await reopened.db.query('sewa_lanjutan'), isEmpty);
    } finally {
      await legacy?.close();
      await AppDatabase.close();
      await directory.delete(recursive: true);
    }
  });

  test('migrasi v4 ke v5 mempertahankan reservasi, biaya awal aman, dan riwayat keluar', () async {
    sqfliteFfiInit();
    final directory = await Directory.systemTemp.createTemp('koswata_v4_migration_');
    final path = '${directory.path}/legacy.db';
    Database? legacy;
    try {
      legacy = await databaseFactoryFfi.openDatabase(path, options: OpenDatabaseOptions(
        version: 4, onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, _) async {
          await AppDatabase.createSchema(db);
          await SeedData.run(db);
          await AppDatabase.upgradeRentalSchema(db);
          await AppDatabase.createSewaLanjutanSchema(db);
        }));
      final people = await legacy.query('penghuni');
      final bills = await legacy.query('tagihan');
      final payments = await legacy.query('pembayaran');
      final requests = await legacy.query('pengajuan');
      final seeker = (await legacy.query('users', where: 'email = ?', whereArgs: ['nadia@temukos.id'])).single['id'] as int;
      final pending = requests.firstWhere((p) => p['user_id'] == seeker && p['status'] == 'menunggu');
      await legacy.update('pengajuan', {'status': 'diterima'}, where: 'id = ?', whereArgs: [pending['id']]);
      final expectedRequests = await legacy.query('pengajuan');
      await legacy.close(); legacy = null;
      final app = await AppDatabase.open(factory: databaseFactoryFfi, path: path);
      expect(await app.db.getVersion(), 5);
      expect(await app.db.query('tagihan'), bills);
      expect(await app.db.query('pembayaran'), payments);
      expect(await app.db.query('sewa_lanjutan'), isEmpty);
      for (final row in await app.db.query('penghuni')) {
        final previous = people.singleWhere((p) => p['id'] == row['id']);
        for (final entry in previous.entries) { expect(row[entry.key], entry.value); }
        expect(row['deposit_wajib'], 0);
        expect(row['deposit_dikembalikan'], 0);
      }
      for (final row in await app.db.query('pengajuan')) {
        final previous = expectedRequests.singleWhere((p) => p['id'] == row['id']);
        for (final entry in previous.entries) { expect(row[entry.key], entry.value); }
        expect(row['deposit'], 0);
        expect(row['listrik'], 'konfirmasi');
      }
      expect((await app.pengajuan.mine(seeker)).firstWhere((r) => r.id == pending['id']).isReserved, isTrue);
    } finally {
      await legacy?.close(); await AppDatabase.close(); await directory.delete(recursive: true);
    }
  });
}
