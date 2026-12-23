// Tes untuk perbaikan temuan [Rendah] di AUDIT.md; nomor grup mengikuti nomor
// temuannya.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
// Hanya untuk tes; sudah terpasang bersama shared_preferences.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/app/app_state.dart';
import 'package:temu_kos/database/barang_dao.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/kamar_dao.dart';
import 'package:temu_kos/database/pembayaran_dao.dart';
import 'package:temu_kos/database/penghuni_dao.dart';
import 'package:temu_kos/models/kos.dart';
import 'package:temu_kos/models/pengajuan.dart';
import 'package:temu_kos/pages/auth/splash_page.dart';
import 'package:temu_kos/pages/pemilik/kamar_list_page.dart';
import 'package:temu_kos/pages/pemilik/pembayaran_form_page.dart';
import 'package:temu_kos/pages/pemilik/pengajuan_page.dart';
import 'package:temu_kos/pages/pencari/cari_kos_page.dart';
import 'package:temu_kos/pages/pencari/detail_gallery.dart';
import 'package:temu_kos/pages/pencari/detail_kos_page.dart';
import 'package:temu_kos/pages/pencari/pengajuan_sheet.dart';
import 'package:temu_kos/pages/penghuni/barang_detail_page.dart';
import 'package:temu_kos/pages/shared/tagihan_page.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/utils/photo_storage.dart';
import 'package:temu_kos/utils/validators.dart';
import 'package:temu_kos/widgets/checkout_impact.dart';
import 'package:temu_kos/widgets/common.dart';
import 'package:temu_kos/widgets/data_loader.dart';

import 'support/harness.dart';

/// Penyimpanan sesi yang selalu gagal.
class _BrokenStore extends SharedPreferencesStorePlatform {
  @override
  Future<bool> clear() async => throw PlatformException(code: 'rusak');
  @override
  Future<Map<String, Object>> getAll() async => {};
  @override
  Future<bool> remove(String key) async => throw PlatformException(code: 'rusak');
  @override
  Future<bool> setValue(String valueType, String key, Object value) async => throw PlatformException(code: 'rusak');
}

PembayaranInput _pay(int penghuni, String bulan, int jumlah) =>
    PembayaranInput(penghuniId: penghuni, bulan: bulan, jumlah: jumlah, tanggalBayar: Clock.today());

PillButton _button(WidgetTester tester, String label) =>
    tester.widget<PillButton>(find.widgetWithText(PillButton, label).first);

void main() {
  setUpHarness();
  setUp(openSeeded);
  tearDown(closeSeeded);

  group('data', () {
    test('2.3 data seed yang dihapus tidak hidup lagi saat aplikasi dibuka ulang', () async {
      await AppDatabase.close();
      final dir = await Directory.systemTemp.createTemp('koswata_seed_');
      addTearDown(() => dir.delete(recursive: true));
      Future<void> open() async =>
          app = await AppDatabase.open(factory: databaseFactoryFfi, path: p.join(dir.path, 'uji.db'));
      await open();
      final users = await count('users');
      expect(await count('kos', "nama = 'Kos Bukit Asri'"), 1);
      await app.db.delete('kos', where: "nama = 'Kos Bukit Asri'");
      await AppDatabase.close();
      await open();
      expect(await count('kos', "nama = 'Kos Bukit Asri'"), 0);
      expect(await count('users'), users);
      await AppDatabase.close();
    });

    test('5.3 panjang komentar dihitung sama dengan SQLite', () async {
      expect(V.reviewComment('👍👍👍'), isNotNull);
      expect(V.reviewComment('${'a' * 590}${'👍' * 10}'), isNull);
      await app.ulasan.save(dimas, await kosId('Kos Teduh'), 5, '${'a' * 590}${'👍' * 10}');
      expect(V.reviewComment('a' * 601), contains('600'));
    });

    test('5.5 mengubah ulasan tidak mengganti tanggal pembuatannya', () async {
      final kos = await kosId('Kos Teduh');
      await app.ulasan.deleteOwn(dimas, kos);
      await app.ulasan.save(dimas, kos, 4, 'Cukup nyaman.');
      at(2026, 12, 20);
      await app.ulasan.save(dimas, kos, 5, 'Nyaman sekali.');
      final row = (await app.db.query('ulasan', where: 'user_id = ? AND kos_id = ?', whereArgs: [dimas, kos])).single;
      expect((row['rating'], row['dibuat_pada']), (5, '2026-12-16'));
    });

    test('6.4 reservasi yang periodenya lewat tidak lagi menahan kamar', () async {
      final a1 = await roomId('A1');
      final id = await app.pengajuan.create(dimas, a1, requestInput('2026-12-20'));
      await app.pengajuan.accept(rani, id, '2026-12-20');
      expect((await app.kamar.getOwned(rani, a1)).reserved, isTrue);
      at(2027, 1, 19);
      expect((await app.kamar.getOwned(rani, a1)).reserved, isTrue);
      at(2027, 1, 20);
      expect((await app.kamar.getOwned(rani, a1)).available, isTrue);
      expect((await app.pengajuan.mine(dimas)).firstWhere((x) => x.id == id).periodPassed, isTrue);
      await app.penghuni.create(rani,
          PenghuniInput(kamarId: a1, nama: 'Manual', noHp: '081311112222', asal: 'Bali', tanggalMasuk: Clock.today()));
    });

    test('6.4 pengajuan yang tanggal mulainya lewat ditandai dan tidak bisa diterima', () async {
      final id = await app.pengajuan.create(dimas, await roomId('A1'), requestInput('2026-12-17'));
      Future<Pengajuan> item() async => (await app.pengajuan.mine(dimas)).firstWhere((x) => x.id == id);
      at(2026, 12, 17);
      expect((await item()).startPassed, isFalse);
      at(2026, 12, 18);
      expect((await item()).startPassed, isTrue);
      await expectLater(app.pengajuan.accept(rani, id, '2026-12-17'), throwsA(anything));
      await app.pengajuan.cancel(dimas, id);
    });

    test('8.6 membuka daftar tagihan berulang tidak menambah baris', () async {
      await app.tagihan.list(rani, owner: true);
      final before = await count('tagihan');
      await app.tagihan.list(rani, owner: true);
      await app.pembayaran.dashboard(rani);
      expect(await count('tagihan'), before);
      at(2027, 2, 3);
      await app.tagihan.list(rani, owner: true);
      expect(await count('tagihan', "bulan = '2027-01'"), greaterThan(0));
      expect(await count('tagihan', "bulan = '2027-02'"), greaterThan(0));
    });

    test('10.5 mencari "ac" memakai kata utuh', () {
      expect(roomTypeMatches('AC', 'ac'), isTrue);
      expect(roomTypeMatches('AC Deluxe', 'ac'), isTrue);
      expect(roomTypeMatches('Non-AC', 'ac'), isFalse);
      expect(roomTypeMatches('Non AC', 'ac'), isFalse);
      expect(roomTypeMatches('Space', 'ac'), isFalse);
      expect(roomTypeMatches('Non-AC', 'non'), isTrue);
    });

    test('10.8 nomor kamar unik juga untuk huruf beraksen', () async {
      final kos = await kosId('Kos Teduh');
      const input = KamarInput(nomor: 'É1', tipe: 'AC', harga: 1000000, fasilitas: []);
      await app.kamar.create(rani, kos, input);
      await expectLater(
          app.kamar.create(rani, kos, const KamarInput(nomor: 'é1', tipe: 'AC', harga: 1000000, fasilitas: [])),
          rejects('sudah digunakan'));
    });

    test('11.8 ringkasan check-out sama dengan akibat sebenarnya', () async {
      final id = await checkedIn(dimas, months: 3);
      await app.pembayaran.create(rani, _pay(id, '2026-12', 400000));
      at(2026, 12, 18);
      final impact = await app.penghuni.checkoutImpact(rani, id);
      final due = impact.outstanding(Clock.today());
      final gone = impact.removed(Clock.today());
      expect((due > 0, gone.length), (true, 2));
      await expectLater(app.penghuni.checkoutImpact(arif, id), denied);
      final before = await count('tagihan', 'penghuni_id = ?', [id]);
      await app.penghuni.checkout(rani, id, Clock.today());
      expect(await count('tagihan', 'penghuni_id = ?', [id]), before - gone.length);
      final left = (await app.tagihan.list(rani, owner: true)).where((t) => t.penghuniId == id);
      expect(left.fold<int>(0, (sum, t) => sum + t.sisa), due);
    });

    test('11.9 akun terhubung yang dinonaktifkan ditandai', () async {
      final id = await residentId('Alya Putri');
      expect((await app.penghuni.getOwned(rani, id)).userActive, isTrue);
      await app.users.setActive(admin, alya, false);
      final person = await app.penghuni.getOwned(rani, id);
      expect((person.userId, person.userActive), (alya, false));
    });

    test('12.3 batas jumlah barang juga dijaga DAO', () async {
      BarangInput item(int n) =>
          BarangInput(nama: 'Sendok', kategori: 'Lainnya', jumlah: n, kondisi: 'Baik', tanggalBeli: '2026-12-01');
      await expectLater(app.barang.create(alya, item(100001)), rejects('Jumlah maksimal 100.000 unit.'));
      await app.barang.create(alya, item(100000));
    });

    test('13.5 dan 14.6 jumlah untuk admin dan dashboard', () async {
      Future<(int, int)> angka() async {
        final row = (await app.users.listForAdmin(admin)).firstWhere((u) => u.user.id == rani);
        return (row.activeResidents, row.reservations);
      }

      final (residents, reservations) = await angka();
      expect(residents, (await app.penghuni.listForOwner(rani)).where((x) => x.isActive).length);
      final id = await app.pengajuan.create(dimas, await roomId('A1'), requestInput('2026-12-20'));
      await app.pengajuan.accept(rani, id, '2026-12-20');
      expect(await angka(), (residents, reservations + 1));

      final open = await app.sewaLanjutan.openCount(rani);
      final other = await app.sewaLanjutan.openCount(arif);
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      await app.sewaLanjutan.requestExit(alya, tenancy.id, '2026-12-30');
      expect((await app.sewaLanjutan.openCount(rani), await app.sewaLanjutan.openCount(arif)), (open + 1, other));
      expect(await app.sewaLanjutan.openCount(rani),
          (await app.sewaLanjutan.list(rani, owner: true)).where((x) => x.isOpen).length);
    });
  });

  group('tampilan data', () {
    test('3.5 urutan bawaan menurut nama, dan nama menentukan nilai yang sama', () async {
      final all = (await app.kos.searchable()).reversed.toList();
      final names = [for (final r in matchListings(all)) r.$1.kos.nama];
      expect(names, [...names]..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase())));
      final unrated = [for (final l in all) KosListing(kos: l.kos, ownerNama: l.ownerNama, emptyRooms: l.emptyRooms,
          totalRooms: l.totalRooms, reviewCount: 0, isPublic: true)];
      expect([for (final r in matchListings(unrated, sort: 'rating')) r.$1.kos.nama], names);
    });

    test('4.5 galeri membedakan foto pengelola dan ilustrasi', () async {
      final kos = (await app.kos.searchable()).first.kos;
      Kos withPhoto(String? path) => Kos(id: kos.id, ownerId: kos.ownerId, nama: kos.nama, alamat: kos.alamat, kota: kos.kota,
          jenis: kos.jenis, noWa: kos.noWa, latitude: kos.latitude, longitude: kos.longitude, fotoPath: path);
      final uploaded = galleryFor(withPhoto('kos_1.jpg'));
      expect(uploaded.map((x) => x.fromOwner), [true, false, false]);
      expect((uploaded.first.label, uploaded.last.label), ('Foto dari pengelola', 'Ilustrasi sudut kamar'));
      final none = galleryFor(withPhoto(null));
      expect((none.length, none.any((x) => x.fromOwner)), (3, false));
      expect(none.map((x) => x.path).toSet().length, 3);
    });

    test('4.7 kos lain paling banyak empat, kota yang sama lebih dulu', () async {
      final all = await app.kos.searchable();
      final current = all.firstWhere((l) => all.any((o) => o.kos.id != l.kos.id && o.kos.kota != l.kos.kota)).kos;
      final many = [for (var i = 0; i < 3; i++) ...all];
      final others = otherListings(many, current);
      expect(others.length, lessThanOrEqualTo(4));
      expect(others.any((l) => l.kos.id == current.id), isFalse);
      final same = [for (final l in others) l.kos.kota == current.kota];
      expect(same, [...same]..sort((a, b) => a == b ? 0 : a ? -1 : 1));
    });

    test('9.10 foto lama dengan path absolut tetap ditemukan', () async {
      final dir = await Directory.systemTemp.createTemp('koswata_foto_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      await PhotoStorage.init();
      final expected = p.join(dir.path, 'kos_photos', 'kos_1.jpg');
      expect(PhotoStorage.resolve('kos_1.jpg'), expected);
      expect(PhotoStorage.resolve(p.join(dir.path, 'lama', 'kos_photos', 'kos_1.jpg')), expected);
    });
  });

  test('1.4 penyimpanan sesi yang gagal tidak menahan masuk atau keluar', () async {
    final original = SharedPreferencesStorePlatform.instance;
    SharedPreferences.setMockInitialValues({});
    SharedPreferences.resetStatic();
    SharedPreferencesStorePlatform.instance = _BrokenStore();
    addTearDown(() {
      SharedPreferencesStorePlatform.instance = original;
      SharedPreferences.resetStatic();
    });
    final state = AppState();
    expect(await state.signIn((await app.users.findById(dimas))!), isFalse);
    expect(state.user?.id, dimas);
    await state.signOut();
    expect(state.user, isNull);
  });

  group('pemuat data', () {
    testWidgets('14.5 Coba lagi menampilkan tanda memuat', (tester) async {
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      var tries = 0;
      await tester.pumpWidget(host(
          state,
          DataLoader<String>(
            load: () async {
              tries++;
              await Future<void>.delayed(const Duration(milliseconds: 100));
              if (tries == 1) throw StateError('gagal');
              return 'isi';
            },
            builder: (_, value) => Text(value),
          )));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.tap(find.text('Coba lagi'));
      await tester.pump();
      expect(find.text('Coba lagi'), findsNothing);
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('isi'), findsOneWidget);
    });

    testWidgets('14.6 tab tersembunyi baru dimuat ulang saat dibuka', (tester) async {
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      var loads = 0;
      Widget page(bool visible) => host(
          state,
          TabVisibility(
            visible: visible,
            child: DataLoader<int>(load: () async => ++loads, builder: (_, value) => Text('muat $value')),
          ));
      await tester.pumpWidget(page(true));
      await tester.pump();
      expect(loads, 1);
      await tester.pumpWidget(page(false));
      state.bump();
      state.bump();
      await tester.pump();
      expect(loads, 1);
      await tester.pumpWidget(page(true));
      await tester.pump();
      await tester.pump();
      expect(find.text('muat 2'), findsOneWidget);
    });
  });

  group('halaman', () {
    testWidgets('6.4 tombol Terima nonaktif setelah tanggal mulai lewat', (tester) async {
      tallScreen(tester);
      final state = (await tester.runAsync(() async {
        await app.pengajuan.create(dimas, await roomId('A1'), requestInput('2026-12-17'));
        at(2026, 12, 18);
        return signedIn(rani);
      }))!;
      await tester.pumpWidget(host(state, const PengajuanPage()));
      await settle(tester);
      expect(find.textContaining('Tanggal mulai sudah lewat'), findsOneWidget);
      expect(_button(tester, 'Terima').onPressed, isNull);
      expect(_button(tester, 'Tolak').onPressed, isNotNull);
    });

    testWidgets('6.5 penghuni tanpa rencana keluar mendapat penjelasan, bukan form', (tester) async {
      tallScreen(tester);
      final (state, listing) = (await tester.runAsync(() async =>
          (await signedIn(alya), (await app.kos.searchable()).first)))!;
      await tester.pumpWidget(host(
          state,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => startRentalRequest(context, listing, listing.emptyRooms.first),
                  child: const Text('ajukan')))));
      await tester.tap(find.text('ajukan'));
      await settle(tester);
      expect(find.text('Kamu masih menghuni kamar'), findsOneWidget);
      expect(find.text('Kirim pengajuan'), findsNothing);
    });

    testWidgets('8.7 dan 8.8 form memilih tunggakan terlama dan memeriksa batas nominal', (tester) async {
      tallScreen(tester);
      final (state, id) = (await tester.runAsync(() async {
        final id = await checkedIn(dimas, months: 3);
        at(2027, 2, 20);
        return (await signedIn(rani), id);
      }))!;
      await tester.pumpWidget(host(state, PembayaranFormPage(prefillPenghuniId: id, initialMonth: '2020-01')));
      await settle(tester);
      expect(find.textContaining('16 Des 2026'), findsWidgets);
      final bill = (await tester.runAsync(() => app.tagihan.list(rani, owner: true)))!.firstWhere((t) => t.penghuniId == id);
      await tester.enterText(find.widgetWithText(TextFormField, '${bill.jumlah}'), '${bill.jumlah + 1}');
      await tester.tap(find.text('Simpan Pembayaran'));
      await settle(tester);
      expect(find.textContaining('sesuai tagihan periode ini'), findsOneWidget);
      expect(await tester.runAsync(() => count('pembayaran', 'penghuni_id = ?', [id])), 0);
    });

    testWidgets('8.10 tagihan dapat dibatasi ke satu penghuni', (tester) async {
      tallScreen(tester);
      final (state, id) = (await tester.runAsync(() async =>
          (await signedIn(rani), await residentId('Alya Putri'))))!;
      await tester.pumpWidget(host(state, TagihanPage(owner: true, penghuniId: id)));
      await settle(tester);
      expect(find.text('Tagihan Alya Putri.'), findsOneWidget);
      final others = (await tester.runAsync(() => app.penghuni.listForOwner(rani)))!.where((x) => x.id != id);
      for (final other in others) {
        expect(find.text(other.nama), findsNothing);
      }
    });

    testWidgets('11.8 ringkasan menyebut sisa tagihan dan tagihan yang dihapus', (tester) async {
      tallScreen(tester);
      final (state, id) = (await tester.runAsync(() async =>
          (await signedIn(rani), await checkedIn(dimas, months: 3))))!;
      await tester.pumpWidget(host(state, CheckoutImpactView(penghuniId: id, date: '2026-12-17')));
      await settle(tester);
      expect(find.textContaining('Sisa tagihan Rp'), findsOneWidget);
      expect(find.textContaining('2 tagihan belum dibayar'), findsOneWidget);
    });

    testWidgets('12.5 menghapus barang tidak menampilkan pesan tidak ditemukan', (tester) async {
      tallScreen(tester);
      final (state, item) = (await tester.runAsync(() async =>
          (await signedIn(alya), (await app.db.query('barang', limit: 1)).single)))!;
      await tester.pumpWidget(host(
          state,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute<void>(builder: (_) => BarangDetailPage(barangId: item['id'] as int))),
                  child: const Text('buka')))));
      await tester.tap(find.text('buka'));
      await settle(tester);
      await tester.tap(find.text('Hapus'));
      await settle(tester);
      await tester.tap(find.text('Hapus Barang'));
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
        await tester.pump(const Duration(milliseconds: 20));
        expect(find.text('Barang tidak ditemukan.'), findsNothing);
      }
      expect(find.text('buka'), findsOneWidget);
      expect(await tester.runAsync(() => count('barang', 'id = ?', [item['id']])), 0);
      await tester.pump(const Duration(seconds: 3));
    });

    testWidgets('1.5 tombol Coba lagi di splash terjangkau pada layar mendatar', (tester) async {
      tester.view.physicalSize = const Size(2400, 1080);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(closeSeeded); // tanpa plugin sqflite, open() gagal
      await tester.pumpWidget(AppScope(state: AppState(), child: const MaterialApp(home: SplashPage())));
      await settle(tester);
      await tester.pump(const Duration(seconds: 3));
      await tester.ensureVisible(find.text('Coba lagi'));
      await tester.pump();
      expect(find.text('Coba lagi').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.runAsync(openSeeded);
    });

    testWidgets('3.3 dan 3.6 hasil Cari malas, wilayah di atas tanggal', (tester) async {
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      await tester.pumpWidget(host(state, const CariKosPage()));
      await settle(tester);
      expect(find.byType(SliverList), findsOneWidget);
      expect(find.text('Nama A-Z'), findsOneWidget);
      await tester.tap(find.text('Seluruh Bali'));
      await settle(tester);
      expect(tester.getTopLeft(find.text('Wilayah Bali')).dy,
          lessThan(tester.getTopLeft(find.textContaining('Tanggal masuk')).dy));
    });
  });
}
