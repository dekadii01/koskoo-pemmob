// Tes regresi untuk temuan Tinggi pada AUDIT.md (8.1, 6.1, dan 4.1).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/app/app_state.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/pembayaran_dao.dart';
import 'package:temu_kos/database/pengajuan_dao.dart';
import 'package:temu_kos/database/penghuni_dao.dart';
import 'package:temu_kos/pages/pencari/detail_kos_page.dart';
import 'package:temu_kos/pages/penghuni/kos_saya_page.dart';
import 'package:temu_kos/utils/clock.dart';

late AppDatabase app;

Future<int> userId(String email) async =>
    (await app.db.query('users', where: 'email = ?', whereArgs: [email])).single['id'] as int;

Future<Map<String, Object?>> room(String kos, String nomor) async => (await app.db.rawQuery(
        'SELECT km.* FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.nama = ? AND km.nomor = ?', [kos, nomor]))
    .single;

Future<void> openDb() async {
  Clock.nowProvider = () => DateTime.utc(2026, 12, 3);
  app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
}

Future<void> closeDb() async {
  await AppDatabase.close();
  Clock.nowProvider = () => DateTime.now().toUtc();
}

Future<AppState> signedIn(String email) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState();
  await state.signIn((await app.users.findById(await userId(email)))!);
  return state;
}

/// SQLite berjalan di isolate nyata, jadi beri waktu di luar jam palsu.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Widget host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: child),
      ),
    );

void main() {
  sqfliteFfiInit();
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('8.1 pindah kamar', () {
    late int rani;
    late Map<String, Object?> alya;
    late Map<String, Object?> a1;

    setUp(() async {
      await openDb();
      rani = await userId('rani@temukos.id');
      alya = (await app.db.rawQuery("SELECT * FROM penghuni WHERE nama = 'Alya Putri'")).single;
      await app.db.update('kamar', {'deposit': 500000}, where: "nomor = 'A1'");
      a1 = await room('Kos Teduh', 'A1');
      expect(a1['harga'], isNot(alya['harga_sewa']));
    });
    tearDown(closeDb);

    Future<void> move() => app.penghuni.update(
          rani,
          alya['id'] as int,
          PenghuniInput(
            kamarId: a1['id'] as int,
            userId: alya['user_id'] as int?,
            nama: alya['nama'] as String,
            noHp: alya['no_hp'] as String,
            asal: alya['asal'] as String,
            tanggalMasuk: alya['tanggal_masuk'] as String,
          ),
        );
    Future<Map<String, Object?>> bill(String month) async => (await app.db
            .query('tagihan', where: 'penghuni_id = ? AND bulan = ?', whereArgs: [alya['id'], month]))
        .single;
    Future<Map<String, Object?>> resident() async =>
        (await app.db.query('penghuni', where: 'id = ?', whereArgs: [alya['id']])).single;

    test('tagihan berjalan tetap, bulan berikutnya memakai tarif baru dan bisa dilunasi', () async {
      await move();
      expect((await bill('2026-12'))['jumlah'], alya['harga_sewa']);
      expect((await bill('2026-12'))['kamar_nomor'], 'A5');

      Clock.nowProvider = () => DateTime.utc(2027, 1, 10);
      await app.tagihan.list(rani, owner: true);
      expect((await bill('2027-01'))['jumlah'], a1['harga']);
      expect((await bill('2027-01'))['kamar_nomor'], 'A1');
      await app.pembayaran.create(
        rani,
        PembayaranInput(
          penghuniId: alya['id'] as int,
          bulan: '2027-01',
          jumlah: a1['harga'] as int,
          tanggalBayar: '2027-01-10',
        ),
      );
    });

    test('bulan yang terlewat sebelum pindah tetap memakai tarif dan kamar lama', () async {
      Clock.nowProvider = () => DateTime.utc(2027, 2, 10);
      await move();
      Clock.nowProvider = () => DateTime.utc(2027, 3, 2);
      await app.tagihan.list(rani, owner: true);
      for (final month in ['2026-12', '2027-01', '2027-02']) {
        expect(((await bill(month))['jumlah'], (await bill(month))['kamar_nomor']), (alya['harga_sewa'], 'A5'));
      }
      expect((await bill('2027-03'))['jumlah'], a1['harga']);
    });

    test('deposit mengikuti kamar baru hanya bila belum ada yang diterima', () async {
      await move();
      expect((await resident())['deposit_wajib'], 500000);
    });

    test('deposit yang sudah diterima tidak berubah saat pindah', () async {
      await app.db.update('penghuni', {'deposit_wajib': 300000}, where: 'id = ?', whereArgs: [alya['id']]);
      await app.deposit.update(rani, alya['id'] as int, 200000, 0, '');
      await move();
      final row = await resident();
      expect((row['deposit_wajib'], row['deposit_diterima']), (300000, 200000));
    });

    test('ubah data tanpa pindah kamar tidak menyentuh tarif', () async {
      await app.db.update('kamar', {'harga': 2000000}, where: 'id = ?', whereArgs: [alya['kamar_id']]);
      await app.penghuni.update(
        rani,
        alya['id'] as int,
        PenghuniInput(
          kamarId: alya['kamar_id'] as int,
          userId: alya['user_id'] as int?,
          nama: 'Alya P.',
          noHp: alya['no_hp'] as String,
          asal: alya['asal'] as String,
          tanggalMasuk: alya['tanggal_masuk'] as String,
        ),
      );
      expect((await resident())['harga_sewa'], alya['harga_sewa']);
    });
  });

  testWidgets('6.1 penghuni aktif melihat dan bisa membatalkan pengajuan berikutnya', (tester) async {
    tester.view.physicalSize = const Size(1080, 4800);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    late AppState state;
    late int alya;
    late int rani;
    late int request;
    await tester.runAsync(() async {
      await openDb();
      alya = await userId('alya@temukos.id');
      rani = await userId('rani@temukos.id');
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      final plan = Clock.dayOffset(Clock.today(), 5);
      final exit = await app.sewaLanjutan.requestExit(alya, tenancy.id, plan);
      await app.sewaLanjutan.decide(rani, exit, approve: true);
      state = await signedIn('alya@temukos.id');
    });
    await tester.pumpWidget(host(state, const KosSayaPage()));
    await settle(tester);
    expect(find.text('Penghuni aktif'), findsOneWidget);
    expect(find.text('Pengajuan sewa'), findsNothing);

    await tester.runAsync(() async {
      request = await app.pengajuan.create(
        alya,
        (await room('Kos Teduh', 'A1'))['id'] as int,
        PengajuanInput(
          nama: 'Alya Putri',
          noHp: '081311112222',
          asal: 'Bali',
          rencanaMasuk: Clock.dayOffset(Clock.today(), 5),
        ),
      );
    });
    state.bump();
    await settle(tester);
    expect(find.text('Penghuni aktif'), findsOneWidget);
    expect(find.text('Pengajuan sewa'), findsOneWidget);
    expect(find.text('Batalkan pengajuan'), findsOneWidget);

    await tester.runAsync(() => app.pengajuan.reject(rani, request, alasan: 'Kamar direnovasi.'));
    state.bump();
    await settle(tester);
    expect(find.textContaining('Kamar direnovasi.'), findsOneWidget);
    expect(find.text('Batalkan pengajuan'), findsNothing);
    await tester.runAsync(closeDb);
  });

  testWidgets('4.1 mengubah durasi mempertahankan posisi gulir dan memuat periode baru', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    // Peta ikut terbangun; cache petanya meminta folder dari path_provider.
    final cache = Directory('${Directory.systemTemp.path}/koswata_peta_tes')..createSync();
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => cache.path);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
    late AppState state;
    late int kos;
    await tester.runAsync(() async {
      await openDb();
      state = await signedIn('dimas@temukos.id');
      kos = (await room('Kos Teduh', 'A1'))['kos_id'] as int;
    });
    await tester.pumpWidget(host(state, DetailKosPage(kosId: kos)));
    await settle(tester);

    final list = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Durasi sewa *'), 250, scrollable: list);
    await settle(tester);
    final before = tester.state<ScrollableState>(list).position.pixels;
    expect(before, greaterThan(300));

    await tester.tap(find.text('1 bulan'));
    await settle(tester);
    await tester.tap(find.text('3 bulan'));
    await settle(tester);

    expect(tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels, closeTo(before, 1));
    expect(find.text('3 bulan'), findsOneWidget);
    expect(find.text('Memuat…'), findsNothing);
    await tester.runAsync(closeDb);
  });

  test('aturan lama tetap: penghuni lain tidak bisa dipindah oleh pemilik lain', () async {
    await openDb();
    addTearDown(closeDb);
    final arif = await userId('arif@temukos.id');
    final alya = (await app.db.rawQuery("SELECT * FROM penghuni WHERE nama = 'Alya Putri'")).single;
    await expectLater(
      app.penghuni.update(
        arif,
        alya['id'] as int,
        PenghuniInput(
          kamarId: (await room('Kos Teduh', 'A1'))['id'] as int,
          nama: 'x',
          noHp: '081311112222',
          asal: 'Bali',
          tanggalMasuk: '2026-12-01',
        ),
      ),
      throwsA(isA<DataException>()),
    );
  });
}
