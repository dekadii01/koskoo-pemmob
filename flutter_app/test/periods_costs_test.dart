import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/kamar_dao.dart';
import 'package:temu_kos/database/pengajuan_dao.dart';
import 'package:temu_kos/models/biaya_sewa.dart';
import 'package:temu_kos/models/pengajuan.dart';
import 'package:temu_kos/utils/clock.dart';

late AppDatabase app;
late int rani, dimas, ayu, a1;
Future<int> user(String email) async =>
  (await app.db.query('users', where: 'email = ?', whereArgs: [email])).single['id'] as int;
PengajuanInput input(String start, {BiayaSewa? costs, int? price}) => PengajuanInput(
  nama: 'Calon penghuni', noHp: '081311112222', asal: 'Bali', rencanaMasuk: start,
  expectedCosts: costs, expectedMonthly: price);
Future<bool> searchable(int room, String start, String end) async =>
  (await app.kos.searchable(start: start, end: end)).any((k) => k.emptyRooms.any((r) => r.id == room));

void main() {
  sqfliteFfiInit();
  setUp(() async {
    Clock.nowProvider = () => DateTime.utc(2026, 12, 3);
    app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
    rani = await user('rani@temukos.id');
    dimas = await user('dimas@temukos.id');
    ayu = await user('ayu@temukos.id');
    a1 = (await app.db.rawQuery("SELECT km.id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.nama = 'Kos Teduh' AND km.nomor = 'A1'")).single['id'] as int;
  });
  tearDown(() async { await AppDatabase.close(); Clock.nowProvider = () => DateTime.now().toUtc(); });

  test('reservasi berurutan boleh, irisan ditolak; satu kamar tidak dihitung dua kali', () async {
    final start = Clock.today();
    final boundary = Clock.addMonths(start, 1);
    final first = await app.pengajuan.create(dimas, a1, input(start));
    await app.pengajuan.accept(rani, first, start);
    final next = await app.pengajuan.create(ayu, a1, input(boundary));
    await app.pengajuan.accept(rani, next, boundary);
    expect((await app.pengajuan.listForOwner(rani)).where((p) => p.kamarId == a1 && p.isReserved), hasLength(2));
    final stats = await app.pembayaran.dashboard(rani);
    expect(stats.reservedRooms, 1);
    expect(stats.emptyRooms, greaterThanOrEqualTo(0));
    final rizky = await user('rizky@temukos.id');
    await expectLater(app.pengajuan.create(rizky, a1, input(Clock.dayOffset(boundary, -1))), throwsA(isA<DataException>()));
    // Backstop SQLite: reservasi irisan juga ditolak jika melewati DAO.
    await expectLater(app.db.insert('pengajuan', {
      'user_id': rizky, 'kamar_id': a1, 'nama': 'Rizky', 'no_hp': '081311112222', 'asal': 'Bali',
      'rencana_masuk': start, 'akhir_sewa': boundary, 'status': 'diterima', 'dibuat_pada': start,
    }), throwsA(isA<DatabaseException>()));
    expect(await searchable(a1, start, boundary), isFalse);
    expect(await searchable(a1, Clock.addMonths(boundary, 1), Clock.addMonths(boundary, 2)), isTrue);
  });

  test('jadwal keluar disetujui membuka periode berikut; tidak membuka check-in aktual', () async {
    final alya = await user('alya@temukos.id');
    final tenancy = (await app.penghuni.activeTenancy(alya))!;
    final plan = Clock.dayOffset(Clock.today(), 7);
    final end = Clock.addMonths(plan, 1);
    expect(await searchable(tenancy.kamarId, plan, end), isFalse);
    final exit = await app.sewaLanjutan.requestExit(alya, tenancy.id, plan);
    expect(await searchable(tenancy.kamarId, plan, end), isFalse);
    await app.sewaLanjutan.decide(rani, exit, approve: true);
    expect(await searchable(tenancy.kamarId, plan, end), isTrue);
    expect(await searchable(tenancy.kamarId, Clock.dayOffset(plan, -1), end), isFalse);
    final request = await app.pengajuan.create(dimas, tenancy.kamarId, input(plan));
    await app.pengajuan.accept(rani, request, plan);
    await expectLater(app.sewaLanjutan.cancel(alya, exit), throwsA(isA<DataException>()));
    // Penghuni lama belum check-out meskipun tanggal rencana telah tiba.
    Clock.nowProvider = () => DateTime.utc(2026, 12, 10);
    expect(await searchable(tenancy.kamarId, plan, end), isFalse);
    await expectLater(app.pengajuan.checkIn(rani, request), throwsA(isA<DataException>()));
    await app.sewaLanjutan.confirmCheckout(rani, exit, plan);
    expect(await app.pengajuan.checkIn(rani, request), greaterThan(0));
  });

  test('akhir kontrak saja tidak membuka kamar; perpanjangan memeriksa reservasi berikut', () async {
    final first = await app.pengajuan.create(dimas, a1, input(Clock.today()));
    await app.pengajuan.accept(rani, first, Clock.today());
    final nextStart = Clock.addMonths(Clock.today(), 1);
    final next = await app.pengajuan.create(ayu, a1, input(nextStart));
    await app.pengajuan.accept(rani, next, nextStart);
    final resident = await app.pengajuan.checkIn(rani, first);
    final farStart = Clock.addMonths(nextStart, 1);
    expect(await searchable(a1, farStart, Clock.addMonths(farStart, 1)), isFalse);
    final price = (await app.kamar.getOwned(rani, a1)).harga;
    await expectLater(app.sewaLanjutan.requestRenewal(dimas, resident, 1,
      expectedPrice: price, expectedStart: nextStart), throwsA(isA<DataException>()));
    expect((await app.penghuni.activeTenancy(dimas))!.akhirSewa, nextStart);
  });

  test('persetujuan perpanjangan mengulang pemeriksaan konflik dan rollback tagihan', () async {
    final first = await app.pengajuan.create(dimas, a1, input(Clock.today()));
    await app.pengajuan.accept(rani, first, Clock.today());
    final resident = await app.pengajuan.checkIn(rani, first);
    final end = (await app.penghuni.activeTenancy(dimas))!.akhirSewa!;
    final price = (await app.kamar.getOwned(rani, a1)).harga;
    final renewal = await app.sewaLanjutan.requestRenewal(dimas, resident, 1, expectedPrice: price, expectedStart: end);
    // Simulasikan komitmen lain yang masuk setelah pengajuan perpanjangan.
    await app.db.insert('pengajuan', {
      'user_id': ayu, 'kamar_id': a1, 'nama': 'Ayu', 'no_hp': '081311112222', 'asal': 'Bali',
      'rencana_masuk': end, 'akhir_sewa': Clock.addMonths(end, 1), 'status': 'diterima', 'dibuat_pada': Clock.today(),
    });
    final before = await app.tagihan.list(dimas);
    await expectLater(app.sewaLanjutan.decide(rani, renewal, approve: true), throwsA(isA<DataException>()));
    expect((await app.penghuni.activeTenancy(dimas))!.akhirSewa, end);
    expect((await app.tagihan.list(dimas)).length, before.length);
  });

  test('biaya disalin saat pengajuan, deposit terpisah dari tagihan dan tercatat manual', () async {
    final room = await app.kamar.getOwned(rani, a1);
    const costs = BiayaSewa(deposit: 500000, listrik: 'terpisah', air: 'termasuk');
    await app.kamar.update(rani, a1, KamarInput(nomor: room.nomor, tipe: room.tipe,
      harga: room.harga, fasilitas: room.fasilitas, biaya: costs));
    await expectLater(app.pengajuan.create(dimas, a1, input(Clock.today(), price: room.harga,
      costs: const BiayaSewa())), throwsA(isA<DataException>()));
    final request = await app.pengajuan.create(dimas, a1, input(Clock.today(), price: room.harga, costs: costs));
    await app.kamar.update(rani, a1, KamarInput(nomor: room.nomor, tipe: room.tipe,
      harga: room.harga + 100000, fasilitas: room.fasilitas, biaya: const BiayaSewa(deposit: 900000)));
    final snapshot = (await app.pengajuan.mine(dimas)).single;
    expect(snapshot.biaya.deposit, 500000);
    expect(snapshot.biaya.listrik, 'terpisah');
    expect(snapshot.biaya.air, 'termasuk');
    await app.pengajuan.accept(rani, request, Clock.today());
    final resident = await app.pengajuan.checkIn(rani, request);
    expect((await app.tagihan.list(dimas)).single.jumlah, room.harga);
    expect((await app.deposit.list(dimas)).single.wajib, 500000);
    await app.deposit.update(rani, resident, 500000, 0, 'Diterima tunai.');
    final arif = await user('arif@temukos.id');
    await expectLater(app.deposit.update(arif, resident, 500000, 500000, ''), throwsA(isA<AccessDenied>()));
    await expectLater(app.deposit.update(dimas, resident, 500000, 0, ''), throwsA(isA<AccessDenied>()));
    await expectLater(app.deposit.update(rani, resident, 600000, 0, ''), throwsA(isA<DataException>()));
    await expectLater(app.deposit.update(rani, resident, 500000, 500001, ''), throwsA(isA<DataException>()));
    await app.penghuni.checkout(rani, resident, Clock.today());
    // Check-out tidak mengembalikan uang otomatis.
    expect((await app.deposit.list(dimas)).single.dikembalikan, 0);
    await app.deposit.update(rani, resident, 500000, 400000, 'Pengembalian sesuai kesepakatan, sisa dibahas langsung.');
    final deposit = (await app.deposit.list(dimas)).single;
    expect(deposit.diterima - deposit.dikembalikan, 100000);
    expect(await app.deposit.list(ayu), isEmpty);
    expect(await app.deposit.list(arif, owner: true), isEmpty);
    await expectLater(app.penghuni.delete(rani, resident), throwsA(isA<DataException>()));
  });

  test('tidak datang hanya pada/sesudah tanggal masuk, menyimpan alasan dan melepas periode', () async {
    final start = Clock.dayOffset(Clock.today(), 1);
    final request = await app.pengajuan.create(dimas, a1, input(start));
    await app.pengajuan.accept(rani, request, start);
    await expectLater(app.pengajuan.cancelByOwner(rani, request, reason: 'Belum hadir', noShow: true), throwsA(isA<DataException>()));
    await expectLater(app.pengajuan.cancel(dimas, request, reason: ''), throwsA(isA<DataException>()));
    final arif = await user('arif@temukos.id');
    await expectLater(app.pengajuan.cancelByOwner(arif, request, reason: 'Tidak datang', noShow: true), throwsA(isA<AccessDenied>()));
    Clock.nowProvider = () => DateTime.utc(2026, 12, 4);
    await app.pengajuan.cancelByOwner(rani, request, reason: 'Sudah dikonfirmasi tidak jadi datang.', noShow: true);
    final history = (await app.pengajuan.mine(dimas)).single;
    expect(history.status, PengajuanStatus.tidakDatang);
    expect(history.alasanBatal, 'Sudah dikonfirmasi tidak jadi datang.');
    expect(await searchable(a1, start, Clock.addMonths(start, 1)), isTrue);
    expect(await app.penghuni.activeTenancy(dimas), isNull);
    expect(await app.deposit.list(dimas), isEmpty);
  });

  test('pembatalan oleh pencari menyimpan alasan dan mengizinkan penarikan jadwal keluar kembali', () async {
    final alya = await user('alya@temukos.id');
    final tenancy = (await app.penghuni.activeTenancy(alya))!;
    final plan = Clock.dayOffset(Clock.today(), 5);
    final exit = await app.sewaLanjutan.requestExit(alya, tenancy.id, plan);
    await app.sewaLanjutan.decide(rani, exit, approve: true);
    final request = await app.pengajuan.create(dimas, tenancy.kamarId, input(plan));
    await app.pengajuan.accept(rani, request, plan);
    await app.pengajuan.cancel(dimas, request, reason: 'Memilih lokasi yang lebih dekat tempat kerja.');
    expect((await app.pengajuan.mine(dimas)).single.alasanBatal, contains('lokasi'));
    await app.sewaLanjutan.cancel(alya, exit);
    expect(await searchable(tenancy.kamarId, plan, Clock.addMonths(plan, 1)), isFalse);
  });

  test('penghuni dapat memesan hunian berikut setelah jadwal keluar, tanpa melepas relasi saat ini', () async {
    final alya = await user('alya@temukos.id');
    final current = (await app.penghuni.activeTenancy(alya))!;
    final plan = Clock.dayOffset(Clock.today(), 5);
    final exit = await app.sewaLanjutan.requestExit(alya, current.id, plan);
    await app.sewaLanjutan.decide(rani, exit, approve: true);
    final next = await app.pengajuan.create(alya, a1, input(plan));
    await app.pengajuan.accept(rani, next, plan);
    expect((await app.penghuni.activeTenancy(alya))!.id, current.id);
    expect((await app.users.findLinkable(rani, 'Alya@temukos.id ', exceptPenghuniId: current.id)).id, alya);
    await expectLater(app.users.findLinkable(rani, 'alya@temukos.id'), throwsA(isA<DataException>()));
    await expectLater(app.sewaLanjutan.cancel(alya, exit), throwsA(isA<DataException>()));
    await app.pengajuan.cancel(alya, next, reason: 'Rencana pindah berubah.');
    await app.sewaLanjutan.cancel(alya, exit);
    expect(await app.penghuni.activeTenancy(alya), isNotNull);
  });
}
