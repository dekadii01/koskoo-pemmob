// Aturan akun, kos, kamar, favorit/ulasan, dan admin
// (AUDIT 1.2, 4.3, 5.2, 9.4, 10.3, 13.4).
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:temu_kos/app/app_state.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/kamar_dao.dart';
import 'package:temu_kos/database/kos_dao.dart';
import 'package:temu_kos/models/biaya_sewa.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/utils/photo_storage.dart';
import 'package:temu_kos/utils/session.dart';
import 'package:temu_kos/utils/validators.dart';

import 'support/harness.dart';

KosInput kos({String nama = 'Kos Baru', String? foto, double lat = -8.5, double lng = 115.2, String wa = '081234567890', int? luas}) =>
    KosInput(nama: nama, alamat: 'Jl. Uji 1', kota: 'Denpasar', jenis: 'Campur', noWa: wa, latitude: lat, longitude: lng, fotoPath: foto, luasKamar: luas);
KamarInput kamar({String nomor = 'Z1', int harga = 1000000, List<String> fasilitas = const ['AC'], BiayaSewa biaya = const BiayaSewa()}) =>
    KamarInput(nomor: nomor, tipe: 'AC', harga: harga, fasilitas: fasilitas, biaya: biaya);

void main() {
  setUpHarness();
  setUp(openSeeded);
  tearDown(closeSeeded);

  group('1.2 registrasi, login, dan sesi', () {
    test('registrasi menormalkan email, menolak ganda dan role admin', () async {
      Future<void> daftar(String email, String role) =>
          app.users.register(nama: 'Uji', email: email, password: 'rahasia1', role: role);
      await daftar(' Baru@Temukos.ID ', 'pemilik');
      final baru = (await app.users.findById(await userId('baru@temukos.id')))!;
      expect((baru.role, baru.statusVerifikasi), ('pemilik', 'pending'));
      await expectLater(daftar('BARU@temukos.id', 'pencari'), rejects('Email sudah terdaftar'));
      await expectLater(daftar('lain@temukos.id', 'admin'), rejects('hanya untuk pencari atau pemilik'));
    });

    test('login membedakan password salah dan akun nonaktif', () async {
      await expectLater(app.users.login('alya@temukos.id', 'salah123'), rejects('Email atau password salah'));
      await expectLater(app.users.login('tidak@ada.id', 'temukos123'), rejects('Email atau password salah'));
      await expectLater(app.users.login('yoga@temukos.id', 'temukos123'), rejects('dinonaktifkan'));
      await expectLater(app.users.login('yoga@temukos.id', 'salah123'), rejects('password salah'));
    });

    test('sesi dipulihkan hanya untuk akun yang masih aktif', () async {
      Future<AppState> restore(int id) async {
        SharedPreferences.setMockInitialValues({});
        await SessionStore.write(id);
        final state = AppState();
        await state.restoreSession();
        return state;
      }

      expect((await restore(dimas)).user!.id, dimas);
      expect(await SessionStore.read(), dimas);
      final gone = await restore(9999);
      expect((gone.user, await SessionStore.read()), (null, null));
      expect(gone.takeNotice(), contains('tidak tersedia'));
      final off = await restore(await userId('yoga@temukos.id'));
      expect((off.user, await SessionStore.read()), (null, null));
      expect(off.takeNotice(), contains('dinonaktifkan'));
      expect(off.takeNotice(), isNull);
    });

    test('refreshSession mengeluarkan akun yang dinonaktifkan; logout menghapus ID', () async {
      final state = await signedIn(dimas);
      await app.users.setActive(admin, dimas, false);
      await state.refreshSession();
      expect((state.user, await SessionStore.read()), (null, null));
      expect(state.takeNotice(), contains('dinonaktifkan'));
      await app.users.setActive(admin, dimas, true);
      final again = await signedIn(dimas);
      await again.signOut();
      expect(await SessionStore.read(), isNull);
      again.continueAsGuest();
      expect((again.isGuest, again.signedIn), (true, false));
    });
  });

  test('4.3 detail kos mengikuti status pemilik; kos penuh tetap terbuka', () async {
    final pesisir = await kosId('Kos Pesisir');
    final teduh = await kosId('Kos Teduh');
    await expectLater(app.kos.publicDetail(pesisir), denied);
    await app.users.decideOwner(admin, kadek, approve: false);
    await expectLater(app.kos.publicDetail(pesisir), denied);
    await app.users.reopenOwner(admin, kadek);
    await app.users.decideOwner(admin, kadek, approve: true);
    expect((await app.kos.publicDetail(pesisir)).kos.id, pesisir);
    final bukit = await app.kos.publicDetail(await kosId('Kos Bukit Asri'));
    expect((bukit.emptyRooms.length, bukit.isSearchable), (0, false));
    await app.users.setActive(admin, rani, false);
    await expectLater(app.kos.publicDetail(teduh), denied);
    expect((await app.kos.searchable()).where((l) => l.kos.ownerId == rani), isEmpty);
  });

  group('5.2 favorit dan ulasan', () {
    test('favorit bolak-balik, khusus pencari, dan tetap terbaca bila kos nonpublik', () async {
      final teduh = await kosId('Kos Teduh');
      expect(await app.favorit.toggle(dimas, teduh), isTrue);
      expect(await app.favorit.kosIds(dimas), {teduh});
      await app.users.setActive(admin, rani, false);
      final saved = await app.kos.listListings(onlyPublic: false, ids: await app.favorit.kosIds(dimas));
      expect((saved.single.kos.id, saved.single.isPublic), (teduh, false));
      expect(await app.favorit.toggle(dimas, teduh), isFalse);
      expect(await app.favorit.kosIds(dimas), isEmpty);
      await expectLater(app.favorit.toggle(arif, teduh), denied);
      await expectLater(app.favorit.toggle(dimas, 9999), rejects('sudah tidak tersedia'));
    });

    test('rating dihitung ulang dan ulasan akun lain tidak tersentuh', () async {
      final lumbung = await kosId('Kos Lumbung'); // 4 dan 3
      Future<(double?, int)> rating() async {
        final l = await app.kos.publicDetail(lumbung);
        return (l.ratingAvg, l.reviewCount);
      }

      expect(await rating(), (3.5, 2));
      expect(await app.ulasan.save(ayu, lumbung, 5, 'Nyaman dan bersih.'), isTrue);
      expect(await rating(), (4.0, 3));
      await app.ulasan.deleteOwn(ayu, lumbung);
      expect(await rating(), (3.5, 2));
      await app.ulasan.deleteOwn(ayu, lumbung); // tidak menghapus milik orang lain
      expect(await rating(), (3.5, 2));
      final target = (await app.ulasan.forKos(lumbung)).firstWhere((u) => u.userId == dimas);
      for (final actor in [rani, dimas]) {
        await expectLater(app.ulasan.adminDelete(actor, target.id), denied);
      }
      await app.ulasan.adminDelete(admin, target.id);
      expect(await rating(), (4.0, 1));
      await expectLater(app.ulasan.adminDelete(admin, target.id), rejects('tidak lagi tersedia'));
    });

    test('batas rating dan panjang komentar', () async {
      final teduh = await kosId('Kos Teduh');
      for (final bad in [0, 6]) {
        await expectLater(app.ulasan.save(ayu, teduh, bad, 'Cukup panjang'), rejects('1–5 bintang'));
      }
      await expectLater(app.ulasan.save(ayu, teduh, 5, ' abcd '), rejects('minimal 5'));
      await expectLater(app.ulasan.save(ayu, teduh, 5, 'a' * 601), rejects('maksimal 600'));
      await app.ulasan.save(ayu, teduh, 5, 'a' * 600);
    });

    test('ulasan sendiri memuat status publik kos', () async {
      expect((await app.ulasan.mine(ayu)).firstWhere((u) => u.kosNama == 'Kos Pesisir').kosPublik, isFalse);
      expect((await app.ulasan.mine(ayu)).firstWhere((u) => u.kosNama == 'Kos Teduh').kosPublik, isTrue);
    });
  });

  group('9.4 kelola kos', () {
    test('pemilik pending boleh menambah kos, tetapi belum tampil', () async {
      final id = await app.kos.create(kadek, kos());
      await app.kamar.create(kadek, id, kamar());
      expect((await app.kos.listOwned(kadek)).any((k) => k.kos.id == id), isTrue);
      expect((await app.kos.searchable()).any((l) => l.kos.id == id), isFalse);
      await expectLater(app.kos.create(dimas, kos()), denied);
    });

    test('kos milik pemilik lain tidak bisa diubah atau dihapus', () async {
      final bukit = await kosId('Kos Bukit Asri');
      await expectLater(app.kos.update(arif, bukit, kos()), denied);
      await expectLater(app.kos.delete(arif, bukit), denied);
      await expectLater(app.kos.adminDelete(rani, bukit), denied);
      expect((await app.kos.getOwned(rani, bukit)).nama, 'Kos Bukit Asri');
    });

    test('input kos divalidasi di lapisan data, termasuk batas Bali', () async {
      for (final bad in [kos(nama: ' '), kos(wa: '12345678901'), kos(luas: 0), kos(luas: 501), kos(lat: -9.0001), kos(lng: 115.8001)]) {
        await expectLater(app.kos.create(rani, bad), throwsA(isA<DataException>()));
      }
      for (final (lat, lng) in [(-9.0, 114.4), (-8.0, 115.8)]) {
        expect(V.validPoint(lat, lng), isTrue);
        await app.kos.create(rani, kos(lat: lat, lng: lng));
      }
      for (final (lat, lng) in [(-9.0001, 115.0), (-7.9999, 115.0), (-8.5, 114.3999), (-8.5, 115.8001)]) {
        expect(V.validPoint(lat, lng), isFalse);
      }
    });

    test('ganti foto mengembalikan path lama; foto yang masih dipakai kos lain terhitung', () async {
      final satu = await app.kos.create(rani, kos(foto: '/foto/a.jpg'));
      final dua = await app.kos.create(rani, kos(nama: 'Kos Dua', foto: '/foto/a.jpg'));
      expect(await app.kos.update(rani, satu, kos(foto: '/foto/a.jpg')), isNull);
      expect(await app.kos.update(rani, satu, kos(foto: '/foto/b.jpg')), '/foto/a.jpg');
      expect(await app.kos.photoUsage('/foto/a.jpg'), 1);
      expect(await app.kos.delete(rani, dua), '/foto/a.jpg');
      expect(await app.kos.photoUsage('/foto/a.jpg'), 0);
    });

    test('hapus kos ikut menghapus favorit dan ulasannya saja', () async {
      final id = await app.kos.create(rani, kos());
      await app.favorit.toggle(dimas, id);
      await app.ulasan.save(dimas, id, 4, 'Cukup nyaman.');
      final lain = (await count('favorit') - 1, await count('ulasan') - 1);
      await app.kos.delete(rani, id);
      expect((await count('favorit'), await count('ulasan')), lain);
    });

    test('PhotoStorage menyalin, menghapus, dan menolak path di luar foldernya', () async {
      final dir = await Directory.systemTemp.createTemp('koswata_foto_');
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await dir.delete(recursive: true);
      });
      final source = File('${dir.path}/asal.PNG')..writeAsBytesSync([1, 2, 3]);
      final saved = await PhotoStorage.save(source.path);
      expect(saved, allOf(startsWith('kos_'), endsWith('.png'), isNot(contains('/'))));
      final stored = PhotoStorage.resolve(saved);
      expect(stored, contains('kos_photos'));
      expect(File(stored).readAsBytesSync(), [1, 2, 3]);
      await PhotoStorage.deleteIfOwned(source.path);
      await PhotoStorage.deleteIfOwned('asset:teduh');
      await PhotoStorage.deleteIfOwned(null);
      expect(source.existsSync(), isTrue);
      await PhotoStorage.deleteIfOwned(saved);
      expect(File(stored).existsSync(), isFalse);
    });
  });

  group('10.3 kelola kamar', () {
    test('kamar pemilik lain tidak bisa dibaca, ditambah, diubah, atau dihapus', () async {
      final a3 = await roomId('A3');
      await expectLater(app.kamar.getOwned(arif, a3), denied);
      await expectLater(app.kamar.create(arif, await kosId('Kos Teduh'), kamar()), denied);
      await expectLater(app.kamar.update(arif, a3, kamar()), denied);
      await expectLater(app.kamar.delete(arif, a3), denied);
      expect((await app.kamar.getOwned(rani, a3)).harga, 1000000);
    });

    test('nomor kamar unik per kos tanpa membedakan kapital', () async {
      final a3 = await roomId('A3');
      await expectLater(app.kamar.update(rani, a3, kamar(nomor: ' a1 ')), rejects('Nomor kamar sudah digunakan'));
      await app.kamar.update(rani, a3, kamar(nomor: 'a3'));
      expect(await roomId('a3'), a3);
      await app.kamar.create(rani, await kosId('Kos Lumbung'), kamar(nomor: 'A1'));
    });

    test('harga, deposit, utilitas, dan fasilitas divalidasi', () async {
      final teduh = await kosId('Kos Teduh');
      for (final bad in [
        kamar(harga: 0),
        kamar(harga: 1000000001),
        kamar(fasilitas: ['Kolam renang']),
        kamar(biaya: const BiayaSewa(deposit: -1)),
        kamar(biaya: const BiayaSewa(listrik: 'gratis')),
      ]) {
        await expectLater(app.kamar.create(rani, teduh, bad), throwsA(isA<DataException>()));
      }
      await app.kamar.create(rani, teduh, kamar(harga: 1000000000));
    });

    test('kamar yang direservasi atau pernah dihuni tidak bisa dihapus', () async {
      await expectLater(app.kamar.delete(rani, await roomId('A2')), rejects('pernah memiliki penghuni'));
      final a3 = await roomId('A3');
      final id = await app.pengajuan.create(dimas, a3, requestInput(Clock.today()));
      await app.pengajuan.accept(rani, id, Clock.today());
      await expectLater(app.kamar.delete(rani, a3), throwsA(isA<DataException>()));
      await app.pengajuan.cancelByOwner(rani, id);
      await app.kamar.delete(rani, a3);
      expect(await count('pengajuan', 'id = ?', [id]), 0);
    });
  });

  group('13.4 admin', () {
    test('hanya admin yang boleh memakai aksi admin', () async {
      final teduh = await kosId('Kos Teduh');
      for (final actor in [rani, dimas]) {
        for (final action in <Future<Object?> Function()>[
          () => app.users.adminStats(actor),
          () => app.users.listForAdmin(actor),
          () => app.users.setActive(actor, ayu, false),
          () => app.users.deleteUser(actor, ayu),
          () => app.users.decideOwner(actor, kadek, approve: true),
          () => app.users.reopenOwner(actor, made),
          () => app.kos.listForAdmin(actor),
          () => app.kos.adminDelete(actor, teduh),
        ]) {
          await expectLater(action(), denied);
        }
      }
      expect((await app.users.findById(ayu))!.isActive, isTrue);
    });

    test('nonaktif tidak mengubah verifikasi; akun admin dilindungi', () async {
      await app.users.setActive(admin, rani, false);
      final off = (await app.users.findById(rani))!;
      expect((off.isActive, off.statusVerifikasi), (false, 'approved'));
      await app.users.setActive(admin, rani, true);
      expect((await app.kos.searchable()).any((l) => l.kos.ownerId == rani), isTrue);
      await expectLater(app.users.deleteUser(admin, admin), rejects('dilindungi'));
      await expectLater(app.users.setActive(admin, admin, false), rejects('dilindungi'));
    });

    test('keputusan verifikasi menyimpan catatan dan hanya sekali', () async {
      await expectLater(app.users.decideOwner(admin, kadek, approve: false, note: 'a' * 241), rejects('240'));
      await app.users.decideOwner(admin, kadek, approve: false, note: ' Dokumen kurang. ');
      final u = (await app.users.findById(kadek))!;
      expect((u.statusVerifikasi, u.catatanPenolakan, u.diverifikasiPada), ('rejected', 'Dokumen kurang.', Clock.today()));
      await expectLater(app.users.decideOwner(admin, kadek, approve: true), rejects('sudah ditinjau'));
      await expectLater(app.users.decideOwner(admin, dimas, approve: true), rejects('bukan pemilik'));
    });

    test('hapus kos oleh admin ditahan kamar; hapus pencari membersihkan datanya', () async {
      await expectLater(app.kos.adminDelete(admin, await kosId('Kos Teduh')), rejects('masih memiliki'));
      await app.kos.adminDelete(admin, await kosId('Kos Bukit Asri'));
      final tenancy = (await app.penghuni.activeTenancy(alya))!;
      final change = await app.sewaLanjutan.requestExit(alya, tenancy.id, Clock.today());
      await app.ulasan.save(alya, tenancy.kosId, 5, 'Betah di sini.');
      await app.users.deleteUser(admin, alya);
      for (final table in ['favorit', 'ulasan', 'pengajuan', 'penghuni', 'sewa_lanjutan']) {
        expect(await count(table, 'user_id = ?', [alya]), 0, reason: table);
      }
      expect(await count('penghuni', 'id = ? AND tanggal_keluar IS NULL', [tenancy.id]), 1);
      expect(await count('barang', 'penghuni_id = ?', [tenancy.id]), 12);
      expect(await count('sewa_lanjutan', 'id = ?', [change]), 1);
    });

    test('angka ringkasan admin sesuai isi tabel', () async {
      final s = await app.users.adminStats(admin);
      expect(s.total, await count('users'));
      expect((s.pencari, s.pemilik, s.admin), (
        await count('users', "role = 'pencari'"),
        await count('users', "role = 'pemilik'"),
        1,
      ));
      expect((s.active, s.kos), (await count('users', "status_aktif = 'aktif'"), await count('kos')));
      expect((s.approvedOwners, s.pendingOwners), (2, 1));
    });
  });
}
