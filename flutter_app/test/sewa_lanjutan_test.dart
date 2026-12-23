// Aturan perpanjangan, pengajuan keluar, dan check-out pada database seed.
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/kamar_dao.dart';
import 'package:temu_kos/database/pembayaran_dao.dart';
import 'package:temu_kos/database/pengajuan_dao.dart';
import 'package:temu_kos/database/penghuni_dao.dart';
import 'package:temu_kos/models/sewa_lanjutan.dart';
import 'package:temu_kos/utils/clock.dart';

late AppDatabase app;
Future<int> user(String email) async =>
  (await app.db.query('users', where: 'email = ?', whereArgs: [email])).single['id'] as int;
Future<int> room() async => (await app.db.rawQuery("SELECT km.id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.nama = 'Kos Teduh' AND km.nomor = 'A1'")).single['id'] as int;

Future<int> checkIn(int seeker, int owner) async {
  final id = await app.pengajuan.create(seeker, await room(), PengajuanInput(
    nama: 'Dimas', noHp: '081311112222', asal: 'Bangli', rencanaMasuk: Clock.today(), durasiBulan: 2));
  await app.pengajuan.accept(owner, id, Clock.today());
  return app.pengajuan.checkIn(owner, id);
}

void main() {
  sqfliteFfiInit();
  setUp(() async {
    Clock.nowProvider = () => DateTime.utc(2026, 12, 3);
    app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });
  tearDown(() async { await AppDatabase.close(); Clock.nowProvider = () => DateTime.now().toUtc(); });

  test('persetujuan menambah periode dan tagihan tanpa mengubah harga lama', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final old = await app.tagihan.list(seeker);
    final oldEnd = (await app.penghuni.activeTenancy(seeker))!.akhirSewa!;
    final currentRoom = await app.kamar.getOwned(owner, await room());
    final newPrice = currentRoom.harga + 100000;
    await app.kamar.update(owner, currentRoom.id, KamarInput(nomor: currentRoom.nomor,
      tipe: currentRoom.tipe, harga: newPrice, fasilitas: currentRoom.fasilitas));
    await expectLater(app.sewaLanjutan.requestRenewal(seeker, resident, 3,
      expectedPrice: currentRoom.harga, expectedStart: oldEnd), throwsA(isA<DataException>()));
    final request = await app.sewaLanjutan.requestRenewal(seeker, resident, 3,
      expectedPrice: newPrice, expectedStart: oldEnd);
    expect((await app.penghuni.activeTenancy(seeker))!.akhirSewa, oldEnd);
    expect(await app.tagihan.list(seeker), hasLength(2));
    await expectLater(app.sewaLanjutan.requestExit(seeker, resident, Clock.today()), throwsA(isA<DataException>()));
    final anotherOwner = await user('arif@temukos.id');
    await expectLater(app.sewaLanjutan.decide(anotherOwner, request, approve: true), throwsA(isA<AccessDenied>()));
    // Harga berubah lagi setelah pengajuan; persetujuan tetap mengikuti penawaran.
    await app.kamar.update(owner, currentRoom.id, KamarInput(nomor: currentRoom.nomor,
      tipe: currentRoom.tipe, harga: newPrice + 50000, fasilitas: currentRoom.fasilitas));
    await app.sewaLanjutan.decide(owner, request, approve: true);
    expect((await app.penghuni.activeTenancy(seeker))!.akhirSewa, Clock.addMonths(oldEnd, 3));
    final bills = await app.tagihan.list(seeker);
    expect(bills, hasLength(5));
    for (final original in old) {
      final after = bills.singleWhere((b) => b.id == original.id);
      expect(after.jumlah, original.jumlah);
      expect(after.mulai, original.mulai);
      expect(after.selesai, original.selesai);
    }
    expect(bills.where((b) => b.mulai.compareTo(oldEnd) >= 0).every((b) => b.jumlah == newPrice), isTrue);
    // Harga hunian sekarang belum berpindah ke tarif tambahan yang masih mendatang.
    expect((await app.penghuni.activeTenancy(seeker))!.harga, currentRoom.harga);
    Clock.nowProvider = () => DateTime.utc(2027, 2, 3);
    expect((await app.penghuni.activeTenancy(seeker))!.harga, newPrice);
    await expectLater(app.sewaLanjutan.decide(owner, request, approve: true), throwsA(isA<DataException>()));
    await expectLater(app.sewaLanjutan.cancel(seeker, request), throwsA(isA<DataException>()));
    expect(await app.tagihan.list(seeker), hasLength(5));
  });

  test('pengajuan keluar dan persetujuan tidak melepas kamar; check-out aktual yang melepas', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final plan = Clock.dayOffset(Clock.today(), 7);
    final request = await app.sewaLanjutan.requestExit(seeker, resident, plan, note: 'Pindah kerja.');
    expect((await app.kamar.getOwned(owner, await room())).occupied, isTrue);
    await expectLater(app.sewaLanjutan.confirmCheckout(owner, request, Clock.today()), throwsA(isA<DataException>()));
    await app.sewaLanjutan.decide(owner, request, approve: true);
    expect(await app.penghuni.activeTenancy(seeker), isNotNull);
    expect((await app.kamar.getOwned(owner, await room())).occupied, isTrue);
    await expectLater(app.sewaLanjutan.confirmCheckout(owner, request, plan), throwsA(isA<DataException>()));
    final anotherOwner = await user('arif@temukos.id');
    await expectLater(app.sewaLanjutan.confirmCheckout(anotherOwner, request, Clock.today()), throwsA(isA<AccessDenied>()));
    // Keberangkatan aktual dapat berbeda dari rencana.
    Clock.nowProvider = () => DateTime.utc(2026, 12, 9);
    await app.sewaLanjutan.confirmCheckout(owner, request, Clock.today());
    expect(await app.penghuni.activeTenancy(seeker), isNull);
    expect((await app.kamar.getOwned(owner, await room())).available, isTrue);
    final history = (await app.sewaLanjutan.list(seeker)).single;
    expect(history.status, SewaLanjutan.tuntas);
    expect(history.keluarAktual, Clock.today());
    expect(history.mulai, plan);
    expect((await app.tagihan.list(seeker)).single.selesai, '2027-01-03');
    expect((await app.tagihan.list(seeker)).single.jumlah, greaterThan(0));
    final alya = await user('alya@temukos.id');
    expect(await app.sewaLanjutan.list(alya), isEmpty);
    await expectLater(app.sewaLanjutan.confirmCheckout(owner, request, Clock.today()), throwsA(isA<DataException>()));
  });

  test('penolakan dan pembatalan mempertahankan kontrak; keluar disetujui dapat ditarik', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final end = (await app.penghuni.activeTenancy(seeker))!.akhirSewa!;
    final price = (await app.kamar.getOwned(owner, await room())).harga;
    final renewal = await app.sewaLanjutan.requestRenewal(seeker, resident, 1, expectedPrice: price, expectedStart: end);
    await app.sewaLanjutan.decide(owner, renewal, approve: false, reason: 'Kamar akan direnovasi.');
    expect((await app.penghuni.activeTenancy(seeker))!.akhirSewa, end);
    expect(await app.tagihan.list(seeker), hasLength(2));
    final exit = await app.sewaLanjutan.requestExit(seeker, resident, Clock.today());
    await app.sewaLanjutan.decide(owner, exit, approve: true);
    final anotherSeeker = await user('nadia@temukos.id');
    await expectLater(app.sewaLanjutan.cancel(anotherSeeker, exit), throwsA(isA<DataException>()));
    await app.sewaLanjutan.cancel(seeker, exit);
    expect(await app.penghuni.activeTenancy(seeker), isNotNull);
    expect((await app.kamar.getOwned(owner, await room())).occupied, isTrue);
    await expectLater(app.sewaLanjutan.confirmCheckout(owner, exit, Clock.today()), throwsA(isA<DataException>()));
  });

  test('check-out mempertahankan pembayaran dan tagihan masa depan yang sudah dibayar', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final future = (await app.tagihan.list(seeker)).firstWhere((b) => b.mulai == '2027-01-03');
    final payment = await app.pembayaran.create(owner, PembayaranInput(penghuniId: resident,
      bulan: future.bulan, jumlah: future.jumlah, tanggalBayar: Clock.today()));
    final request = await app.sewaLanjutan.requestExit(seeker, resident, Clock.today());
    await app.sewaLanjutan.decide(owner, request, approve: true);
    Clock.nowProvider = () => DateTime.utc(2026, 12, 4);
    await app.sewaLanjutan.confirmCheckout(owner, request, Clock.today());
    final kept = (await app.tagihan.list(seeker)).singleWhere((b) => b.id == future.id);
    expect(kept.sisa, 0);
    expect(kept.dibayar, future.jumlah);
    expect((await app.pembayaran.getOwned(owner, payment)).jumlah, future.jumlah);
  });

  test('checkout manual menutup pengajuan aktif dan menjaga riwayat', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final end = (await app.penghuni.activeTenancy(seeker))!.akhirSewa!;
    final price = (await app.kamar.getOwned(owner, await room())).harga;
    await app.sewaLanjutan.requestRenewal(seeker, resident, 1, expectedPrice: price, expectedStart: end);
    await app.penghuni.checkout(owner, resident, Clock.today());
    expect((await app.sewaLanjutan.list(seeker)).single.status, SewaLanjutan.dibatalkan);
    await expectLater(app.sewaLanjutan.requestRenewal(seeker, resident, 1,
      expectedPrice: price, expectedStart: end), throwsA(isA<AccessDenied>()));
  });

  test('hunian lama bulanan dapat mengajukan kontrak mulai bulan depan', () async {
    final seeker = await user('alya@temukos.id');
    final owner = await user('rani@temukos.id');
    final detail = (await app.penghuni.tenancyDetail(seeker))!;
    final oldBills = await app.tagihan.list(seeker);
    final request = await app.sewaLanjutan.requestRenewal(seeker, detail.penghuni.id, 2,
      expectedPrice: detail.kamar.harga, expectedStart: '2027-01-01');
    await app.sewaLanjutan.decide(owner, request, approve: true);
    expect((await app.penghuni.activeTenancy(seeker))!.akhirSewa, '2027-03-01');
    final bills = await app.tagihan.list(seeker);
    expect(bills.length, oldBills.length + 2);
    expect(bills.where((b) => b.mulai.compareTo('2027-01-01') >= 0).length, 2);
    expect((await app.tagihan.list(seeker)).length, bills.length);
  });

  test('validasi tanggal, durasi dan identitas; pending menahan perubahan relasi', () async {
    final seeker = await user('dimas@temukos.id');
    final owner = await user('rani@temukos.id');
    final resident = await checkIn(seeker, owner);
    final tenancy = (await app.penghuni.activeTenancy(seeker))!;
    final price = (await app.kamar.getOwned(owner, await room())).harga;
    await expectLater(app.sewaLanjutan.requestRenewal(seeker, resident, 0,
      expectedPrice: price, expectedStart: tenancy.akhirSewa!), throwsA(isA<DataException>()));
    await expectLater(app.sewaLanjutan.requestExit(seeker, resident, Clock.dayOffset(Clock.today(), -1)), throwsA(isA<DataException>()));
    await expectLater(app.sewaLanjutan.requestExit(seeker, resident, Clock.dayOffset(tenancy.akhirSewa!, 1)), throwsA(isA<DataException>()));
    final anotherSeeker = await user('nadia@temukos.id');
    await expectLater(app.sewaLanjutan.requestExit(anotherSeeker, resident, Clock.today()), throwsA(isA<AccessDenied>()));
    await app.sewaLanjutan.requestExit(seeker, resident, Clock.today());
    await expectLater(app.penghuni.update(owner, resident, PenghuniInput(kamarId: tenancy.kamarId,
      nama: tenancy.nama, noHp: tenancy.noHp, asal: tenancy.asal,
      tanggalMasuk: tenancy.tanggalMasuk, userId: anotherSeeker)), throwsA(isA<DataException>()));
  });
}
