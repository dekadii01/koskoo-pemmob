// Aturan pengajuan, kelanjutan sewa, penghuni, dan uang
// (AUDIT 6.3, 7.5, 8.5, 11.6, 14.4).
import 'package:flutter_test/flutter_test.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/pembayaran_dao.dart';
import 'package:temu_kos/database/penghuni_dao.dart';
import 'package:temu_kos/utils/clock.dart';

import 'support/harness.dart';

Future<PenghuniInput> person(String nomor, {String? masuk, int? akun}) async => PenghuniInput(
    kamarId: await roomId(nomor), nama: 'Uji', noHp: '081311112222', asal: 'Bali', tanggalMasuk: masuk ?? Clock.today(), userId: akun);
PembayaranInput pay(int resident, String month, int amount) =>
    PembayaranInput(penghuniId: resident, bulan: month, jumlah: amount, tanggalBayar: Clock.today());

void main() {
  setUpHarness();
  setUp(openSeeded);
  tearDown(closeSeeded);

  group('6.3 keputusan pengajuan', () {
    Future<int> request({String? start, int months = 1, int? seeker}) async =>
        app.pengajuan.create(seeker ?? dimas, await roomId('A1'), requestInput(start ?? Clock.today(), months: months));
    Future<String> status(int id) async =>
        (await app.db.query('pengajuan', where: 'id = ?', whereArgs: [id])).single['status'] as String;

    test('tolak: alasan dibatasi, hanya pemilik kos, dan hanya sekali', () async {
      final id = await request();
      await expectLater(app.pengajuan.reject(rani, id, alasan: 'a' * 241), rejects('240'));
      await expectLater(app.pengajuan.reject(arif, id), denied);
      await app.pengajuan.reject(rani, id, alasan: 'Direnovasi.');
      expect((await app.pengajuan.mine(dimas)).single.alasanTolak, 'Direnovasi.');
      await expectLater(app.pengajuan.reject(rani, id), rejects('sudah diputuskan'));
      await expectLater(app.pengajuan.accept(rani, id, Clock.today()), rejects('sudah diputuskan'));
    });

    test('akun nonaktif: sesi pemilik tetap, pengajuan tidak berubah', () async {
      final id = await request();
      await app.pengajuan.accept(rani, id, Clock.today());
      await app.users.setActive(admin, dimas, false);
      await expectLater(app.pengajuan.checkIn(rani, id),
          throwsA(allOf(isA<DataException>(), isNot(isA<SessionInvalid>()))));
      await app.users.setActive(admin, rani, false);
      await expectLater(app.pengajuan.checkIn(rani, id), throwsA(isA<SessionInvalid>()));
      expect(await status(id), 'diterima');
    });

    test('tanggal yang sudah lewat menutup persetujuan dan check-in', () async {
      final late = await request();
      at(2026, 12, 17);
      await expectLater(app.pengajuan.accept(rani, late, '2026-12-16'), rejects('sudah lewat'));
      await app.pengajuan.cancel(dimas, late);
      final next = await request();
      await app.pengajuan.accept(rani, next, Clock.today());
      at(2027, 1, 17);
      await expectLater(app.pengajuan.checkIn(rani, next), rejects('sudah berakhir'));
    });

    test('pihak lain tidak bisa check-in atau membatalkan', () async {
      final id = await request();
      await expectLater(app.pengajuan.cancel(nadia, id), rejects('tidak dapat dibatalkan'));
      await app.pengajuan.accept(rani, id, Clock.today());
      await expectLater(app.pengajuan.checkIn(arif, id), denied);
      await expectLater(app.pengajuan.cancelByOwner(arif, id), denied);
      expect(await status(id), 'diterima');
    });

    test('durasi 1–12 bulan dan masuk maksimal 90 hari', () async {
      for (final months in [0, 13]) {
        await expectLater(request(months: months), rejects('1–12 bulan'));
      }
      await expectLater(request(start: Clock.dayOffset(Clock.today(), 91)), rejects('90 hari'));
      await request(start: Clock.dayOffset(Clock.today(), 90), months: 12);
    });

    test('check-in dibatalkan utuh bila salah satu tagihan gagal dibuat', () async {
      final id = await request(months: 3);
      await app.pengajuan.accept(rani, id, Clock.today());
      final before = (await count('penghuni'), await count('tagihan'));
      await app.db.execute("CREATE TRIGGER gagal BEFORE INSERT ON tagihan WHEN NEW.bulan = '2027-02' "
          "BEGIN SELECT RAISE(ABORT, 'uji'); END");
      await expectLater(app.pengajuan.checkIn(rani, id), throwsA(anything));
      expect((await count('penghuni'), await count('tagihan')), before);
      expect((await app.pengajuan.mine(dimas)).single.isReserved, isTrue);
      await app.db.execute('DROP TRIGGER gagal');
      await app.pengajuan.checkIn(rani, id);
      expect(await count('tagihan'), before.$2 + 3);
    });
  });

  group('7.5 kelanjutan sewa', () {
    Future<int> renew(int seeker, int resident, int months) async {
      final t = (await app.penghuni.tenancyDetail(seeker))!;
      return app.sewaLanjutan.requestRenewal(seeker, resident, months,
          expectedPrice: t.kamar.harga, expectedStart: t.penghuni.akhirSewa ?? '${Clock.monthOffset(Clock.currentMonth(), 1)}-01');
    }

    test('perpanjangan tidak bisa disetujui setelah kontrak berakhir', () async {
      final id = await checkedIn(dimas, months: 1);
      final change = await renew(dimas, id, 1);
      at(2027, 1, 16);
      await expectLater(app.sewaLanjutan.decide(rani, change, approve: true), rejects('telah berakhir'));
      await app.sewaLanjutan.decide(rani, change, approve: false, reason: 'Kedaluwarsa.');
    });

    test('penawaran hunian bulanan kedaluwarsa saat ganti bulan', () async {
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      final change = await renew(alya, tenancy.id, 2);
      at(2027, 1, 2);
      await expectLater(app.sewaLanjutan.decide(rani, change, approve: true), rejects('Periode kontrak berubah'));
      expect((await app.penghuni.activeTenancy(alya))!.akhirSewa, isNull);
    });

    test('pemohon nonaktif atau terhapus tidak memperpanjang, tetapi bisa ditolak', () async {
      final id = await checkedIn(dimas);
      final change = await renew(dimas, id, 1);
      await app.users.setActive(admin, dimas, false);
      await expectLater(app.sewaLanjutan.decide(rani, change, approve: true),
          throwsA(allOf(isA<DataException>(), isNot(isA<SessionInvalid>()))));
      await app.users.deleteUser(admin, dimas);
      await expectLater(app.sewaLanjutan.decide(rani, change, approve: true), rejects('tidak lagi tertaut'));
      await expectLater(app.sewaLanjutan.decide(rani, change, approve: false), rejects('alasan penolakan'));
      await app.sewaLanjutan.decide(rani, change, approve: false, reason: 'Akun dihapus.');
    });

    test('rencana keluar milik akun terhapus tetap bisa dibatalkan pemilik', () async {
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      final exit = await app.sewaLanjutan.requestExit(alya, tenancy.id, '2026-12-30');
      await expectLater(app.sewaLanjutan.cancelApprovedExit(rani, exit, reason: 'x'), rejects('sudah disetujui'));
      await app.sewaLanjutan.decide(rani, exit, approve: true);
      await app.users.deleteUser(admin, alya);
      await expectLater(app.sewaLanjutan.cancelApprovedExit(rani, exit, reason: ' '), rejects('alasan'));
      await app.sewaLanjutan.cancelApprovedExit(rani, exit, reason: 'Tetap tinggal.');
      expect(await count('penghuni', 'id = ? AND tanggal_keluar IS NULL', [tenancy.id]), 1);
    });

    test('perpanjangan dari tanggal 31 tetap menghasilkan satu tagihan per bulan', () async {
      at(2026, 12, 31);
      final id = await checkedIn(dimas, months: 1); // sampai 31 Jan
      await app.sewaLanjutan.decide(rani, await renew(dimas, id, 2), approve: true);
      final rows = await app.db.query('tagihan', where: 'penghuni_id = ?', whereArgs: [id], orderBy: 'mulai');
      expect([for (final b in rows) (b['bulan'], b['mulai'], b['selesai'])], [
        ('2026-12', '2026-12-31', '2027-01-31'),
        ('2027-01', '2027-01-31', '2027-02-28'),
        ('2027-02', '2027-02-28', '2027-03-31'),
      ]);
      expect((await app.penghuni.activeTenancy(dimas))!.akhirSewa, '2027-03-31');
    });

    test('konfirmasi check-out menolak tanggal sebelum masuk dan masa depan', () async {
      final tenancy = (await app.penghuni.activeTenancy(alya))!; // masuk 1 Nov
      final exit = await app.sewaLanjutan.requestExit(alya, tenancy.id, '2026-12-20');
      await app.sewaLanjutan.decide(rani, exit, approve: true);
      await expectLater(app.sewaLanjutan.confirmCheckout(rani, exit, '2026-10-31'), rejects('antara tanggal masuk'));
      await expectLater(app.sewaLanjutan.confirmCheckout(rani, exit, '2026-12-17'), rejects('masa depan'));
      await app.sewaLanjutan.confirmCheckout(rani, exit, Clock.today());
      expect(await app.penghuni.activeTenancy(alya), isNull);
    });
  });

  group('8.5 dan 14.4 uang', () {
    test('pembayaran pemilik lain tidak bisa dibaca, dibuat, diubah, atau dihapus', () async {
      final alyaP = await residentId('Alya Putri');
      final id = await app.pembayaran.create(rani, pay(alyaP, '2026-12', 100000));
      await expectLater(app.pembayaran.getOwned(arif, id), denied);
      await expectLater(app.pembayaran.create(arif, pay(alyaP, '2026-12', 1)), denied);
      await expectLater(app.pembayaran.update(arif, id, pay(alyaP, '2026-12', 1)), denied);
      await expectLater(app.pembayaran.delete(arif, id), denied);
      expect((await app.pembayaran.getOwned(rani, id)).jumlah, 100000);
    });

    test('pindah bulan atau penghuni ditolak bila bentrok atau tanpa tagihan', () async {
      final alyaP = await residentId('Alya Putri');
      final komang = await residentId('Komang Adi');
      final id = await app.pembayaran.create(rani, pay(alyaP, '2026-12', 100000));
      await expectLater(app.pembayaran.update(rani, id, pay(alyaP, '2026-11', 100000)), throwsA(isA<DataException>()));
      await expectLater(app.pembayaran.update(rani, id, pay(alyaP, '2027-06', 100000)), rejects('Tidak ada tagihan'));
      await expectLater(app.pembayaran.update(rani, id, pay(alyaP, '2026-12', 900001)), rejects('melebihi'));
      await app.pembayaran.update(rani, id, pay(komang, '2026-12', 200000));
      final moved = await app.pembayaran.getOwned(rani, id);
      expect((moved.penghuniId, moved.nomorKamarSnapshot, moved.jumlah), (komang, 'A2', 200000));
    });

    test('dashboard mengikuti cicilan, pelunasan, dan hapus tanpa memengaruhi pemilik lain', () async {
      Future<(int, int, int)> angka(int owner) async {
        final s = await app.pembayaran.dashboard(owner);
        final unpaid = await app.pembayaran.unpaid(owner);
        expect((s.unpaidCount, s.unpaidTotal), (unpaid.length, unpaid.fold<int>(0, (a, p) => a + p.sisaTagihan)));
        return (s.paidTotal, s.unpaidCount, s.unpaidTotal);
      }

      final lain = await angka(arif);
      final (paid, n, total) = await angka(rani);
      final alyaP = await residentId('Alya Putri');
      final id = await app.pembayaran.create(rani, pay(alyaP, '2026-12', 300000));
      expect(await angka(rani), (paid + 300000, n, total - 300000));
      await app.pembayaran.update(rani, id, pay(alyaP, '2026-12', 900000));
      expect(await angka(rani), (paid + 900000, n - 1, total - 900000));
      await app.pembayaran.delete(rani, id);
      expect(await angka(rani), (paid, n, total));
      expect(await angka(arif), lain);
    });

    test('bulan yang terlewat tetap ditagih dan ditandai terlambat', () async {
      final id = await app.penghuni.create(rani, await person('A1'));
      at(2027, 3, 1);
      final bills = (await app.tagihan.list(rani, owner: true)).where((t) => t.penghuniId == id).toList();
      expect([for (final b in bills) (b.bulan, b.status)], [
        ('2027-03', 'Belum dibayar'),
        ('2027-02', 'Terlambat'),
        ('2027-01', 'Terlambat'),
        ('2026-12', 'Terlambat'),
      ]);
      expect(bills.last.mulai, '2026-12-16');
      // Tunggakan sebelum bulan ini ikut dashboard walau penghuni sudah keluar.
      final before = await app.pembayaran.dashboard(rani);
      await app.penghuni.checkout(rani, id, '2027-02-10');
      expect((await app.pembayaran.dashboard(rani)).overdueTotal, before.overdueTotal);
    });
  });

  group('11.6 penghuni', () {
    test('tambah manual memakai harga dan deposit kamar', () async {
      await app.db.update('kamar', {'deposit': 500000}, where: "nomor = 'A1'");
      final id = await app.penghuni.create(rani, await person('A1', akun: dimas));
      await app.tagihan.list(rani, owner: true);
      final bill = (await app.db.query('tagihan', where: 'penghuni_id = ?', whereArgs: [id])).single;
      expect((bill['bulan'], bill['mulai'], bill['jumlah'], bill['kamar_nomor']), ('2026-12', '2026-12-16', 1200000, 'A1'));
      expect((await app.deposit.list(rani, owner: true)).single.wajib, 500000);
      expect((await app.penghuni.activeTenancy(dimas))!.id, id);
    });

    test('pindah kamar menolak kamar terisi, direservasi, dan beda kos', () async {
      final alyaP = await residentId('Alya Putri');
      Future<void> move(String nomor) async => app.penghuni.update(rani, alyaP, await person(nomor, masuk: '2026-11-01', akun: alya));
      await expectLater(move('A2'), rejects('sudah ditempati'));
      await expectLater(move('D1'), rejects('kos yang sama'));
      await expectLater(move('B1'), denied);
      final booked = await app.pengajuan.create(dimas, await roomId('A3'), requestInput(Clock.today()));
      await app.pengajuan.accept(rani, booked, Clock.today());
      await expectLater(move('A3'), throwsA(isA<DataException>()));
      await move('A1');
      expect((await app.penghuni.getOwned(rani, alyaP)).kamarNomor, 'A1');
    });

    test('hunian kontrak: kamar dan tanggal masuk terkunci, hapus ditolak dengan alasannya', () async {
      final id = await checkedIn(dimas);
      await expectLater(app.penghuni.update(rani, id, await person('A3', akun: dimas)), rejects('periode kontrak'));
      await expectLater(app.penghuni.update(rani, id, await person('A1', masuk: '2026-12-10', akun: dimas)), rejects('check-in'));
      await expectLater(app.penghuni.delete(rani, id), rejects('kontrak dari pengajuan sewa'));
      await expectLater(app.penghuni.unlinkSelf(dimas, id), rejects('Ajukan keluar'));
    });

    test('check-out hanya antara tanggal masuk dan hari ini, dan hanya sekali', () async {
      final id = await app.penghuni.create(rani, await person('A1', masuk: '2026-12-10'));
      await expectLater(app.penghuni.checkout(rani, id, '2026-12-09'), rejects('antara tanggal masuk'));
      await expectLater(app.penghuni.checkout(rani, id, '2026-12-17'), rejects('masa depan'));
      await app.penghuni.checkout(rani, id, '2026-12-12');
      await expectLater(app.penghuni.checkout(rani, id, '2026-12-12'), rejects('sudah tidak aktif'));
    });

    test('penghuni pemilik lain tidak bisa dibaca, diubah, dikeluarkan, atau dihapus', () async {
      final id = await app.penghuni.create(rani, await person('A1'));
      await expectLater(app.penghuni.getOwned(arif, id), denied);
      await expectLater(app.penghuni.update(arif, id, await person('A1')), denied);
      await expectLater(app.penghuni.checkout(arif, id, Clock.today()), denied);
      await expectLater(app.penghuni.delete(arif, id), denied);
      await app.penghuni.delete(rani, id);
      expect(await count('penghuni', 'id = ?', [id]), 0);
    });

    test('barang pencari menahan pelepasan tautan', () async {
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      await expectLater(app.penghuni.unlinkSelf(alya, tenancy.id), rejects('12 barang'));
      await app.db.delete('barang', where: 'penghuni_id = ?', whereArgs: [tenancy.id]);
      await app.penghuni.unlinkSelf(alya, tenancy.id);
      expect(await app.penghuni.activeTenancy(alya), isNull);
    });
  });
}
