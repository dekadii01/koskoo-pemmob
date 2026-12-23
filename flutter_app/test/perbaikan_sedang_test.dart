// Tes regresi untuk temuan Sedang pada AUDIT.md (aturan data dan sesi).
import 'dart:io';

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
import 'package:temu_kos/pages/pencari/cari_kos_page.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/utils/validators.dart';
import 'package:temu_kos/widgets/actions.dart';

late AppDatabase app;
late int rani, arif, admin, dimas, alya;

Future<int> userId(String email) async =>
    (await app.db.query('users', where: 'email = ?', whereArgs: [email])).single['id'] as int;
Future<int> room(String nomor) async => (await app.db.rawQuery(
        "SELECT km.id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.nama = 'Kos Teduh' AND km.nomor = ?", [nomor]))
    .single['id'] as int;
void at(int year, int month, int day) => Clock.nowProvider = () => DateTime.utc(year, month, day);

/// Gagal dengan pesan tertentu, bukan sekadar sembarang DataException.
Matcher rejects(String text) =>
    throwsA(isA<DataException>().having((e) => e.message, 'pesan', contains(text)));

Future<int> resident(String masuk, {int? kamar, int? akun}) async => app.penghuni.create(
    rani,
    PenghuniInput(
        kamarId: kamar ?? await room('A1'), nama: 'Uji', noHp: '081311112222', asal: 'Bali', tanggalMasuk: masuk, userId: akun));
Future<void> moveStart(int id, String masuk) async => app.penghuni.update(rani, id,
    PenghuniInput(kamarId: await room('A1'), nama: 'Uji', noHp: '081311112222', asal: 'Bali', tanggalMasuk: masuk));
Future<List<Map<String, Object?>>> bills(int id) =>
    app.db.query('tagihan', where: 'penghuni_id = ?', whereArgs: [id], orderBy: 'bulan');
Future<int> request(String start, {int months = 1, int? kamar}) async => app.pengajuan.create(
    dimas,
    kamar ?? await room('A1'),
    PengajuanInput(nama: 'Dimas', noHp: '081311112222', asal: 'Bali', rencanaMasuk: start, durasiBulan: months));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  setUpAll(() => initializeDateFormatting('id_ID'));
  setUp(() async {
    at(2026, 12, 16);
    app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    rani = await userId('rani@temukos.id');
    arif = await userId('arif@temukos.id');
    admin = await userId('admin@temukos.id');
    dimas = await userId('dimas@temukos.id');
    alya = await userId('alya@temukos.id');
  });
  tearDown(() async {
    await AppDatabase.close();
    Clock.nowProvider = () => DateTime.now().toUtc();
  });

  test('1.1 refreshSession yang selesai setelah logout tidak memulihkan sesi', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.signIn((await app.users.findById(dimas))!);
    final pending = state.refreshSession();
    await state.signOut();
    await pending;
    expect(state.user, isNull);
  });

  test('2.1 database versi lebih baru ditolak tanpa diubah', () async {
    await AppDatabase.close();
    final dir = await Directory.systemTemp.createTemp('koswata_baru_');
    final path = '${dir.path}/baru.db';
    try {
      final newer = await databaseFactoryFfi.openDatabase(path,
          options: OpenDatabaseOptions(version: 99, onCreate: (db, _) => db.execute('CREATE TABLE tanda (id INTEGER)')));
      await newer.close();
      await expectLater(AppDatabase.open(factory: databaseFactoryFfi, path: path), throwsA(isA<DatabaseTooNew>()));
      final again = await databaseFactoryFfi.openDatabase(path);
      expect(await again.getVersion(), 99);
      await again.close();
    } finally {
      await dir.delete(recursive: true);
    }
  });

  test('4.2 nomor WhatsApp selalu nomor Indonesia', () {
    for (final raw in ['081234567890', '81234567890', '+62 812-3456-7890', '62081234567890']) {
      expect(waNumber(raw), '6281234567890', reason: raw);
      expect(V.phone(raw), isNull, reason: raw);
    }
    expect(V.phone('12345678901'), isNotNull);
  });

  test('3.2 harga dan fasilitas dicocokkan pada kamar yang sama; 4.3 detail nonpublik ditolak', () async {
    final all = await app.kos.searchable();
    const ac = SearchFilter(facilities: ['AC'], max: 1000000);
    expect(matchListings(all, filter: ac).where((r) => r.$1.kos.nama == 'Kos Teduh'), isEmpty);
    expect(matchListings(all, query: ' TEDUH ').single.$1.kos.nama, 'Kos Teduh');
    final teduh = all.firstWhere((l) => l.kos.nama == 'Kos Teduh').kos.id;
    await app.users.setActive(admin, rani, false);
    await expectLater(app.kos.publicDetail(teduh), throwsA(isA<AccessDenied>()));
    await expectLater(app.kos.publicDetail(9999), throwsA(isA<DataException>()));
  });

  test('7.2 reservasi setelah akhir kontrak tidak menghalangi penarikan; 7.3 pemilik bisa membatalkan', () async {
    final first = await request(Clock.today(), months: 2);
    await app.pengajuan.accept(rani, first, Clock.today());
    final id = await app.pengajuan.checkIn(rani, first); // kontrak 16 Des - 16 Feb
    final exit = await app.sewaLanjutan.requestExit(dimas, id, '2027-02-01');
    await app.sewaLanjutan.decide(rani, exit, approve: true);
    Future<int> book(String email, String start) async {
      final who = await userId(email);
      final r = await app.pengajuan.create(who, await room('A1'),
          PengajuanInput(nama: 'Lain', noHp: '081311112223', asal: 'Bali', rencanaMasuk: start));
      await app.pengajuan.accept(rani, r, start);
      return r;
    }

    final overlap = await book('ayu@temukos.id', '2027-02-05');
    await expectLater(app.sewaLanjutan.cancel(dimas, exit), rejects('sudah dipesan'));
    await expectLater(app.sewaLanjutan.cancelApprovedExit(rani, exit, reason: 'x'), rejects('sudah dipesan'));
    await app.pengajuan.cancelByOwner(rani, overlap);
    await book('ayu@temukos.id', '2027-02-16');
    await expectLater(app.sewaLanjutan.cancelApprovedExit(arif, exit, reason: 'x'), throwsA(isA<AccessDenied>()));
    await app.sewaLanjutan.cancelApprovedExit(rani, exit, reason: 'Tetap tinggal.');
    expect((await app.sewaLanjutan.list(dimas)).single.status, 'dibatalkan');
  });

  test('7.4 rencana keluar yang tanggalnya lewat tidak bisa disetujui', () async {
    final id = (await app.penghuni.activeTenancy(alya))!.id;
    final exit = await app.sewaLanjutan.requestExit(alya, id, '2026-12-18');
    at(2026, 12, 20);
    await expectLater(app.sewaLanjutan.decide(rani, exit, approve: true), rejects('sudah lewat'));
  });

  test('8.2 periode setelah keluar tidak ditagih walau sudah dicicil', () async {
    final r = await request(Clock.today(), months: 2);
    await app.pengajuan.accept(rani, r, Clock.today());
    final id = await app.pengajuan.checkIn(rani, r);
    await app.pembayaran.create(
        rani, PembayaranInput(penghuniId: id, bulan: '2027-01', jumlah: 100000, tanggalBayar: Clock.today()));
    await app.penghuni.checkout(rani, id, Clock.today());
    final bill = (await app.tagihan.list(rani, owner: true, month: '2027-01')).firstWhere((t) => t.penghuniId == id);
    expect((bill.sisa, bill.status, bill.dibayar), (0, 'Periode dibatalkan', 100000));
  });

  test('11.2 koreksi tanggal masuk menyesuaikan tagihan dan menjaga yang sudah dibayar', () async {
    final id = await resident('2026-12-16');
    await app.tagihan.list(rani, owner: true);
    expect((await bills(id)).single['mulai'], '2026-12-16');
    await moveStart(id, '2026-12-05');
    expect((await bills(id)).single['mulai'], '2026-12-05');
    at(2027, 1, 20);
    await app.tagihan.list(rani, owner: true);
    final paid = await app.pembayaran.create(
        rani, PembayaranInput(penghuniId: id, bulan: '2026-12', jumlah: 1000, tanggalBayar: Clock.today()));
    await expectLater(moveStart(id, '2027-01-10'), rejects('Sudah ada pembayaran'));
    expect(await bills(id), hasLength(2)); // transaksi dibatalkan utuh
    await app.pembayaran.delete(rani, paid);
    await moveStart(id, '2027-01-10');
    await app.tagihan.list(rani, owner: true);
    expect([for (final b in await bills(id)) (b['bulan'], b['mulai'])], [('2027-01', '2027-01-10')]);
  });

  test('11.5 salah input dapat dihapus selama belum ada riwayat; 11.7 periode tidak beririsan', () async {
    final id = await resident('2026-12-01');
    await app.tagihan.list(rani, owner: true);
    await app.penghuni.delete(rani, id);
    expect(await bills(id), isEmpty);
    final stay = await resident('2026-12-01');
    await app.penghuni.checkout(rani, stay, '2026-12-10');
    await expectLater(resident('2026-12-09'), rejects('masih ditempati'));
    final next = await resident('2026-12-10'); // hari yang sama boleh
    await expectLater(moveStart(next, '2026-12-05'), rejects('masih ditempati'));
  });

  test('11.3 akun dicari lewat email persis; 11.4 pencari bisa melepas tautan', () async {
    expect((await app.users.findLinkable(rani, ' DIMAS@temukos.id ')).id, dimas);
    await expectLater(app.users.findLinkable(rani, 'dimas'), throwsA(isA<DataException>()));
    await expectLater(app.users.findLinkable(rani, 'yoga@temukos.id'), rejects('Tidak ada akun'));
    await expectLater(app.users.findLinkable(dimas, 'alya@temukos.id'), throwsA(isA<AccessDenied>()));
    final id = await resident('2026-12-01', akun: dimas);
    await expectLater(app.penghuni.unlinkSelf(alya, id), throwsA(isA<AccessDenied>()));
    await app.penghuni.unlinkSelf(dimas, id);
    expect(await app.penghuni.activeTenancy(dimas), isNull);
    expect((await app.penghuni.getOwned(rani, id)).isActive, isTrue);
  });

  test('10.1 kamar dengan pengajuan menunggu tidak bisa dihapus', () async {
    final kamar = await room('A3');
    final id = await request(Clock.today(), kamar: kamar);
    final used = await app.db.query('penghuni', where: 'kamar_id = ?', whereArgs: [kamar]);
    expect(used, isEmpty);
    await expectLater(app.kamar.delete(rani, kamar), rejects('pengajuan sewa yang menunggu'));
    await app.pengajuan.reject(rani, id);
    await app.kamar.delete(rani, kamar);
  });

  test('13.1 akun pencari nonaktif tidak mengakhiri sesi pemilik; 13.2 reservasi menahan hapus akun', () async {
    final id = await request(Clock.today());
    await app.users.setActive(admin, dimas, false);
    await expectLater(app.pengajuan.accept(rani, id, Clock.today()),
        throwsA(allOf(isA<DataException>(), isNot(isA<SessionInvalid>()))));
    await app.users.setActive(admin, dimas, true);
    await app.pengajuan.accept(rani, id, Clock.today());
    await expectLater(app.users.deleteUser(admin, dimas), rejects('reservasi'));
    await app.pengajuan.cancelByOwner(rani, id);
    await app.users.deleteUser(admin, dimas);
  });

  test('13.3 pemilik ditolak bisa ditinjau ulang hanya oleh admin', () async {
    final made = await userId('made@temukos.id');
    await expectLater(app.users.reopenOwner(rani, made), throwsA(isA<AccessDenied>()));
    await app.users.reopenOwner(admin, made);
    final fresh = (await app.users.findById(made))!;
    expect((fresh.statusVerifikasi, fresh.catatanPenolakan), ('pending', null));
    await app.users.decideOwner(admin, made, approve: true);
    await expectLater(app.users.reopenOwner(admin, made), rejects('ditolak'));
  });

  test('8.4 dashboard memisahkan tunggakan bulan sebelumnya dan milik pemilik lain', () async {
    final before = await app.pembayaran.dashboard(rani);
    final other = await app.pembayaran.dashboard(arif);
    final id = await resident('2026-12-01');
    final price = (await app.penghuni.getOwned(rani, id)).harga;
    final now = await app.pembayaran.dashboard(rani);
    expect(now.unpaidCount, before.unpaidCount + 1);
    expect(now.unpaidTotal, before.unpaidTotal + price);
    expect(now.unpaidCount, (await app.pembayaran.unpaid(rani)).length);
    expect((now.overdueCount, now.overdueTotal), (before.overdueCount, before.overdueTotal));
    expect((await app.pembayaran.dashboard(arif)).unpaidTotal, other.unpaidTotal);
    at(2027, 1, 5);
    final later = await app.pembayaran.dashboard(rani);
    expect(later.overdueTotal, now.overdueTotal + now.unpaidTotal);
  });
}
