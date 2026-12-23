// Tes tampilan untuk temuan Sedang (AUDIT 1.2, 3.1, 3.2, 6.3, 9.1, 9.2, 14.1, 14.4).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:temu_kos/app/app_state.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/models/kos.dart';
import 'package:temu_kos/pages/auth/login_page.dart';
import 'package:temu_kos/pages/auth/splash_page.dart';
import 'package:temu_kos/pages/pemilik/pengajuan_page.dart';
import 'package:temu_kos/pages/pencari/card_deck.dart';
import 'package:temu_kos/pages/pencari/cari_kos_page.dart';
import 'package:temu_kos/pages/pencari/pengajuan_sheet.dart';
import 'package:temu_kos/pages/penghuni/barang_form_page.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/utils/kos_draft.dart';
import 'package:temu_kos/widgets/bottom_nav.dart';
import 'package:temu_kos/widgets/data_loader.dart';

import 'support/harness.dart';

void main() {
  setUpHarness();
  setUp(openSeeded);
  tearDown(closeSeeded);

  group('14.4 DataLoader', () {
    late Future<String> Function() load;
    Future<AppState> show(WidgetTester tester, {List<Object?> deps = const [], bool custom = false}) async {
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      await tester.pumpWidget(host(
          state,
          DataLoader<String>(
            deps: deps,
            load: () => load(),
            deniedBuilder: custom ? (_, e) => Text('khusus: ${e.message}') : null,
            builder: (_, data) => Text(data),
          )));
      await tester.pump();
      return state;
    }

    testWidgets('gagal lalu Coba lagi', (tester) async {
      load = () => Future.error(StateError('rusak'));
      await show(tester);
      expect(find.textContaining('Data belum dapat dimuat'), findsOneWidget);
      load = () async => 'isi';
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('isi'), findsOneWidget);
    });

    testWidgets('hasil lama yang terlambat tidak menimpa periode baru', (tester) async {
      final lama = Completer<String>();
      load = () => lama.future;
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      Widget page(int dep) => host(state, DataLoader<String>(deps: [dep], load: () => load(), builder: (_, d) => Text(d)));
      await tester.pumpWidget(page(1));
      load = () async => 'baru';
      await tester.pumpWidget(page(2));
      await tester.pump();
      lama.complete('lama');
      await tester.pump();
      await tester.pump();
      expect((find.text('baru').evaluate().length, find.text('lama').evaluate().length), (1, 0));
    });

    testWidgets('bump memuat ulang sambil mempertahankan data terakhir', (tester) async {
      load = () async => 'satu';
      final state = await show(tester);
      final dua = Completer<String>();
      load = () => dua.future;
      state.bump();
      await tester.pump();
      await tester.pump();
      expect(find.text('satu'), findsOneWidget);
      dua.complete('dua');
      await tester.pump();
      await tester.pump();
      expect(find.text('dua'), findsOneWidget);
    });

    testWidgets('deniedBuilder dipakai untuk akses ditolak', (tester) async {
      load = () => Future.error(const AccessDenied('bukan milikmu'));
      await show(tester, custom: true);
      expect(find.text('khusus: bukan milikmu'), findsOneWidget);
    });

    testWidgets('SessionInvalid mengeluarkan akun', (tester) async {
      load = () => Future.error(const SessionInvalid('Sesi habis.'));
      final state = await show(tester);
      await settle(tester);
      expect(state.user, isNull);
      expect(state.takeNotice(), 'Sesi habis.');
    });
  });

  testWidgets('1.2 splash gagal menampilkan Coba lagi, lalu membuka halaman masuk', (tester) async {
    tallScreen(tester, height: 2400);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(closeSeeded); // tanpa plugin sqflite, open() gagal
    await tester.pumpWidget(AppScope(state: AppState(), child: const MaterialApp(home: SplashPage())));
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.textContaining('Database aplikasi belum dapat disiapkan'), findsOneWidget);
    await tester.runAsync(openSeeded);
    await tester.tap(find.text('Coba lagi'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
    expect(find.byType(LoginPage), findsOneWidget);
  });

  testWidgets('logo dan tulisan splash berada di tengah layar', (tester) async {
    tallScreen(tester);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(AppScope(state: AppState(), child: const MaterialApp(home: SplashPage())));
    final tengah = tester.getCenter(find.byType(Scaffold)).dx;
    expect(tester.getCenter(find.text('Tempat pulang. Awal cerita.')).dx, moreOrLessEquals(tengah, epsilon: 1));
    expect(tester.getCenter(find.textContaining('Kos Bali')).dx, moreOrLessEquals(tengah, epsilon: 1));
    await settle(tester);
    await tester.pump(const Duration(seconds: 3));
    await settle(tester);
  });

  group('3.1 dan 3.2 pencarian', () {
    testWidgets('urutan harga, rating, kota, dan jenis', (tester) async {
      final all = (await tester.runAsync(app.kos.searchable))!;
      List<String> names({SearchFilter filter = const SearchFilter(), String sort = 'name'}) =>
          [for (final r in matchListings(all, filter: filter, sort: sort)) r.$1.kos.nama];
      // Termurah dari kamar kosong: Lumbung 900 rb, Teduh 1 jt, Sela 1,15 jt, Ruang 1,65 jt.
      expect(names(sort: 'price'), ['Kos Lumbung', 'Kos Teduh', 'Kos Sela', 'Kos Ruang']);
      final rated = names(sort: 'rating');
      expect((rated.first, rated.last), ('Kos Ruang', 'Kos Sela'));
      // Dengan AC, urutan memakai kamar AC termurah, bukan kamar termurah.
      expect(names(filter: const SearchFilter(facilities: ['AC']), sort: 'price'), ['Kos Teduh', 'Kos Sela', 'Kos Ruang']);
      expect(names(filter: const SearchFilter(city: 'Badung')), ['Kos Ruang']);
      expect(names(filter: const SearchFilter(type: 'Putra')), ['Kos Sela']);
    });

    testWidgets('halaman Cari menyaring saat mengetik', (tester) async {
      tallScreen(tester);
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      await tester.pumpWidget(host(state, const CariKosPage()));
      await settle(tester);
      expect(find.textContaining('Kos Sela'), findsWidgets);
      await tester.enterText(find.byType(EditableText).first, 'teduh');
      await settle(tester);
      expect(find.textContaining('Kos Teduh'), findsWidgets);
      expect(find.textContaining('Kos Sela'), findsNothing);
    });

    Future<List<int>> deck(WidgetTester tester, List<KosListing> listings, {bool reduce = false}) async {
      tallScreen(tester, height: 2400);
      final opened = <int>[];
      await tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(size: const Size(411, 914), disableAnimations: reduce),
          child: Scaffold(body: Center(child: SizedBox(width: 340,
              child: CardDeck(listings: listings, favorites: const {}, onOpen: opened.add, onFavorite: (_) {})))),
        ),
      ));
      await tester.pump();
      return opened;
    }

    /// Kartu depan menurut pengumuman pembaca layar ("Kos X, Rp … 2 dari 4.").
    Finder front(KosListing l) => find.byWidgetPredicate((w) =>
        w is Semantics && (w.properties.liveRegion ?? false) && (w.properties.label ?? '').startsWith('${l.kos.nama},'));
    Finder labelled(String label) => find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label);

    testWidgets('kartu: ketuk dan geser ke berikutnya, geseran pendek kembali, panah membuka detail', (tester) async {
      final all = (await tester.runAsync(app.kos.searchable))!;
      final opened = await deck(tester, all);
      expect(front(all[0]), findsOneWidget);
      await tester.drag(labelled('${all[0].kos.nama}. Lihat kos berikutnya'), const Offset(-80, 0));
      await tester.pumpAndSettle();
      expect(front(all[0]), findsOneWidget);
      await tester.tap(labelled('${all[0].kos.nama}. Lihat kos berikutnya'));
      await tester.pumpAndSettle();
      expect(front(all[1]), findsOneWidget);
      await tester.drag(labelled('${all[1].kos.nama}. Lihat kos berikutnya'), const Offset(220, 0));
      await tester.pumpAndSettle();
      expect(front(all[2]), findsOneWidget);
      await tester.tap(labelled('Lihat detail ${all[2].kos.nama}'));
      expect(opened, [all[2].kos.id]);
    });

    testWidgets('kartu: tanpa animasi langsung berganti; kosong memberi penjelasan', (tester) async {
      final all = (await tester.runAsync(app.kos.searchable))!;
      await deck(tester, all, reduce: true);
      await tester.tap(labelled('${all[0].kos.nama}. Lihat kos berikutnya'));
      await tester.pump();
      expect(front(all[1]), findsOneWidget);
      await deck(tester, const []);
      expect(find.text('Belum ada kos tersedia.'), findsOneWidget);
    });

    testWidgets('kartu: banyak kos memakai hitungan, tidak meluap di layar kecil', (tester) async {
      final base = (await tester.runAsync(app.kos.searchable))!.first;
      final raw = (await tester.runAsync(() => app.db.query('kos', where: 'id = ?', whereArgs: [base.kos.id])))!.single;
      final many = [
        for (var i = 0; i < 18; i++)
          KosListing(
              kos: Kos.fromMap({...raw, 'id': 100 + i, 'nama': 'Kos $i'}),
              ownerNama: base.ownerNama,
              isPublic: true,
              emptyRooms: base.emptyRooms,
              totalRooms: base.totalRooms,
              reviewCount: 0),
      ];
      await deck(tester, many);
      expect(find.text('1 dari 18'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('14.1 tab bawah punya aksi ketuk untuk pembaca layar', (tester) async {
    final handle = tester.ensureSemantics();
    final picked = <int>[];
    final state = (await tester.runAsync(() => signedIn(dimas)))!;
    await tester.pumpWidget(host(state,
        RoleBottomNav(items: pencariNav, current: 0, horizontalPadding: false, onSelect: picked.add)));
    for (final (i, item) in pencariNav.indexed) {
      // BottomNavigationBar menambah urutan tab di baris kedua label.
      final node = tester.getSemantics(find.bySemanticsLabel(RegExp('^${item.label}(\n|\$)')));
      expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue, reason: item.label);
      node.owner!.performAction(node.id, SemanticsAction.tap);
      expect(picked.last, i);
    }
    handle.dispose();
  });

  testWidgets('9.2 form yang berubah meminta konfirmasi sebelum ditutup', (tester) async {
    tallScreen(tester);
    final state = (await tester.runAsync(() => signedIn(alya)))!;
    await tester.pumpWidget(host(
        state,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BarangFormPage())),
                child: const Text('buka')))));
    Future<void> open() async {
      await tester.tap(find.text('buka'));
      await settle(tester);
      expect(find.byType(BarangFormPage), findsOneWidget);
    }

    await open();
    await tester.tap(find.text('Batal'));
    await settle(tester);
    expect(find.byType(BarangFormPage), findsNothing); // belum diisi: langsung tutup

    await open();
    await tester.enterText(find.byType(EditableText).first, 'Kipas angin');
    await tester.tap(find.text('Batal'));
    await settle(tester);
    expect(find.text('Buang isian ini?'), findsOneWidget);
    await tester.tap(find.text('Batal').last);
    await settle(tester);
    expect(find.text('Kipas angin'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse); // keyboard tidak muncul lagi

    await tester.binding.handlePopRoute(); // tombol kembali Android
    await settle(tester);
    await tester.tap(find.text('Buang isian'));
    await settle(tester);
    expect(find.byType(BarangFormPage), findsNothing);
    expect(await tester.runAsync(() => count('barang', "nama = 'Kipas angin'")), 0);
  });

  test('9.1 titipan Form Kos hanya kembali sekali ke akun dan kos yang sama', () async {
    SharedPreferences.setMockInitialValues({});
    await KosDraft.save(rani, null, {'nama': 'Kos Baru', 'kota': null});
    expect(await KosDraft.take(arif, null), isNull);
    expect(await KosDraft.take(rani, 3), isNull);
    expect(await KosDraft.take(rani, null), {'nama': 'Kos Baru', 'kota': null});
    expect(await KosDraft.take(rani, null), isNull);
    SharedPreferences.setMockInitialValues({'temukos.draft.kos': 'rusak'});
    expect(await KosDraft.take(rani, null), isNull);
  });

  group('6.3 tampilan pengajuan', () {
    testWidgets('form: validasi, kirim, lalu pengajuan kedua diberi penjelasan', (tester) async {
      tallScreen(tester);
      final state = (await tester.runAsync(() => signedIn(dimas)))!;
      final teduh = (await tester.runAsync(() async => app.kos.publicDetail(await kosId('Kos Teduh'))))!;
      await tester.pumpWidget(host(
          state,
          Builder(
              builder: (context) => TextButton(
                  onPressed: () => startRentalRequest(context, teduh, teduh.emptyRooms.first), child: const Text('ajukan')))));
      await tester.tap(find.text('ajukan'));
      await settle(tester);
      await tester.tap(find.text('Kirim pengajuan'));
      await settle(tester);
      expect(await tester.runAsync(() => count('pengajuan', 'user_id = ?', [dimas])), 0);
      final fields = find.byType(EditableText);
      await tester.enterText(fields.at(1), '081311112222');
      await tester.enterText(fields.at(2), 'Bali');
      await tester.tap(find.text('Kirim pengajuan'));
      await settle(tester);
      expect(find.textContaining('Pengajuan terkirim'), findsOneWidget);
      expect(await tester.runAsync(() => count('pengajuan', "user_id = ? AND status = 'menunggu'", [dimas])), 1);
      await tester.tap(find.text('ajukan'));
      await settle(tester);
      expect(find.text('Masih menunggu'), findsOneWidget);
    });

    testWidgets('pemilik menolak dengan alasan dari halaman Pengajuan Sewa', (tester) async {
      tallScreen(tester);
      final id = (await tester.runAsync(() async => app.pengajuan.create(dimas, await roomId('A3'), requestInput(Clock.today()))))!;
      await tester.runAsync(() async => app.db.delete('pengajuan', where: 'user_id = ?', whereArgs: [nadia]));
      final state = (await tester.runAsync(() => signedIn(rani)))!;
      await tester.pumpWidget(host(state, const PengajuanPage()));
      await settle(tester);
      await tester.tap(find.text('Tolak'));
      await settle(tester);
      await tester.enterText(find.byType(EditableText).last, 'Sedang direnovasi.');
      await tester.tap(find.text('Ya, Tolak'));
      await settle(tester);
      final row = (await tester.runAsync(() => app.db.query('pengajuan', where: 'id = ?', whereArgs: [id])))!.single;
      expect((row['status'], row['alasan_tolak']), ('ditolak', 'Sedang direnovasi.'));
    });
  });
}
