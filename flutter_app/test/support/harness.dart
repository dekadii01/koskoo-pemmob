// Penyiapan bersama untuk tes yang memakai database seed di memori.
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
import 'package:temu_kos/database/pengajuan_dao.dart';
import 'package:temu_kos/utils/clock.dart';

late AppDatabase app;
late int rani, arif, kadek, made, admin, alya, nadia, dimas, ayu;

/// Menetapkan "hari ini" (WITA).
void at(int year, int month, int day) => Clock.nowProvider = () => DateTime.utc(year, month, day);

void setUpHarness() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(() async {
    await initializeDateFormatting('id_ID');
    // Font bawaan tes berbentuk kotak selebar ukuran huruf sehingga teks
    // tampak meluap. Roboto dari SDK mewakili lebar DM Sans yang sebenarnya.
    final font = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf');
    if (font.existsSync()) {
      final bytes = font.readAsBytesSync();
      for (final weight in ['regular', '500', '600', '700']) {
        await (FontLoader('DMSans_$weight')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
    }
  });
}

Future<void> openSeeded() async {
  at(2026, 12, 16);
  app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  Future<int> id(String email) => userId('$email@temukos.id');
  rani = await id('rani');
  arif = await id('arif');
  kadek = await id('kadek');
  made = await id('made');
  admin = await id('admin');
  alya = await id('alya');
  nadia = await id('nadia');
  dimas = await id('dimas');
  ayu = await id('ayu');
}

Future<void> closeSeeded() async {
  await AppDatabase.close();
  Clock.nowProvider = () => DateTime.now().toUtc();
}

Future<int> _one(String sql, List<Object?> args) async => (await app.db.rawQuery(sql, args)).single.values.first as int;
Future<int> userId(String email) => _one('SELECT id FROM users WHERE email = ?', [email]);
Future<int> kosId(String nama) => _one('SELECT id FROM kos WHERE nama = ?', [nama]);
Future<int> residentId(String nama) => _one('SELECT id FROM penghuni WHERE nama = ?', [nama]);

/// ID kamar dari nomornya; nomor pada seed unik di semua kos.
Future<int> roomId(String nomor) => _one('SELECT id FROM kamar WHERE nomor = ?', [nomor]);
Future<int> count(String table, [String where = '1 = 1', List<Object?> args = const []]) =>
    _one('SELECT COUNT(*) FROM $table WHERE $where', args);

PengajuanInput requestInput(String start, {int months = 1}) => PengajuanInput(
    nama: 'Calon', noHp: '081311112222', asal: 'Bali', rencanaMasuk: start, durasiBulan: months);

/// Mengajukan, menerima, dan check-in hari ini di kamar milik Rani.
Future<int> checkedIn(int seeker, {String nomor = 'A1', int months = 2}) async {
  final id = await app.pengajuan.create(seeker, await roomId(nomor), requestInput(Clock.today(), months: months));
  await app.pengajuan.accept(rani, id, Clock.today());
  return app.pengajuan.checkIn(rani, id);
}

/// Cocok dengan [DataException] berpesan tertentu, bukan sembarang kegagalan.
Matcher rejects(String text) => throwsA(isA<DataException>().having((e) => e.message, 'pesan', contains(text)));
final denied = throwsA(isA<AccessDenied>());

Future<AppState> signedIn(int id) async {
  SharedPreferences.setMockInitialValues({});
  final state = AppState();
  await state.signIn((await app.users.findById(id))!);
  return state;
}

/// SQLite berjalan di isolate nyata, jadi beri waktu di luar jam palsu.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

void tallScreen(WidgetTester tester, {double height = 4800}) {
  tester.view.physicalSize = Size(1080, height);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
}

Widget host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        navigatorKey: rootNavigatorKey,
        scaffoldMessengerKey: rootMessengerKey,
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: Scaffold(body: child),
      ),
    );
