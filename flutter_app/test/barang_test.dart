import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/barang_dao.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/models/barang.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/widgets/form_fields.dart';

void main() {
  sqfliteFfiInit();

  test('Barang bolak-balik lewat JSON tanpa kehilangan data', () {
    const barang = Barang(
      id: 7,
      penghuniId: 3,
      nama: 'Kipas "meja"',
      kategori: 'Elektronik',
      jumlah: 2,
      kondisi: 'Rusak',
      tanggalBeli: '2026-12-01',
    );
    final decoded = jsonDecode(jsonEncode(barang.toJson())) as Map<String, dynamic>;
    final hasil = Barang.fromJson(decoded);
    expect(hasil.toJson(), barang.toJson());
    expect(hasil.nama, 'Kipas "meja"');
    expect(hasil.jumlah, 2);
  });

  group('CRUD barang', () {
    late AppDatabase app;
    late int alya;
    late int gede;

    Future<int> userId(String email) async =>
        (await app.db.query('users', where: 'email = ?', whereArgs: [email])).first['id'] as int;

    BarangInput input({String nama = 'Kipas', int jumlah = 1, String kategori = 'Elektronik', String? tanggal}) =>
        BarangInput(
          nama: nama,
          kategori: kategori,
          jumlah: jumlah,
          kondisi: 'Baik',
          tanggalBeli: tanggal ?? Clock.today(),
        );

    setUp(() async {
      Clock.nowProvider = () => DateTime.now().toUtc();
      app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
      alya = await userId('alya@temukos.id');
      gede = await userId('gede@temukos.id');
    });
    tearDown(AppDatabase.close);

    test('tambah, ubah, lalu hapus', () async {
      final awal = (await app.barang.list(alya)).length;
      final id = await app.barang.create(alya, input());
      expect(await app.barang.list(alya), hasLength(awal + 1));

      await app.barang.update(alya, id, input(nama: 'Kipas meja', jumlah: 3));
      final diubah = await app.barang.get(alya, id);
      expect((diubah.nama, diubah.jumlah), ('Kipas meja', 3));

      await app.barang.delete(alya, id);
      expect(await app.barang.list(alya), hasLength(awal));
    });

    test('isian tidak valid ditolak', () async {
      final besok = Clock.dayOffset(Clock.today(), 1);
      for (final salah in [input(nama: ' '), input(jumlah: 0), input(kategori: 'Mebel'), input(tanggal: besok)]) {
        await expectLater(app.barang.create(alya, salah), throwsA(isA<DataException>()));
      }
    });

    test('penghuni lain tidak bisa mengubah atau menghapus', () async {
      final id = await app.barang.create(alya, input());
      await expectLater(app.barang.update(gede, id, input(nama: 'Diambil')), throwsA(isA<DataException>()));
      await expectLater(app.barang.delete(gede, id), throwsA(isA<DataException>()));
      expect((await app.barang.get(alya, id)).nama, 'Kipas');
    });
  });

  testWidgets('pesan error pilihan dan tanggal hilang setelah nilai dipilih', (tester) async {
    final form = GlobalKey<FormState>();
    String? kategori;
    String? tanggal;
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('id', 'ID'),
      supportedLocales: const [Locale('id', 'ID')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => Form(
            key: form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(children: [
              SelectField<String>(
                label: 'Kategori',
                value: kategori,
                options: const [SelectOption('Elektronik', 'Elektronik')],
                validator: (v) => v == null ? 'Pilih kategori barang.' : null,
                onChanged: (v) => setState(() => kategori = v),
              ),
              DateField(
                label: 'Tanggal beli',
                value: tanggal,
                validator: (v) => v == null ? 'Tanggal beli wajib diisi.' : null,
                onChanged: (v) => setState(() => tanggal = v),
              ),
            ]),
          ),
        ),
      ),
    ));
    expect(form.currentState!.validate(), isFalse);
    await tester.pump();
    expect(find.text('Pilih kategori barang.'), findsOneWidget);
    expect(find.text('Tanggal beli wajib diisi.'), findsOneWidget);

    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elektronik'));
    await tester.pumpAndSettle();
    expect(kategori, 'Elektronik');
    expect(find.text('Pilih kategori barang.'), findsNothing);
    expect(find.text('Tanggal beli wajib diisi.'), findsOneWidget);

    await tester.tap(find.text('Pilih tanggal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pilih'));
    await tester.pumpAndSettle();
    expect(tanggal, isNotNull);
    expect(find.text('Tanggal beli wajib diisi.'), findsNothing);
    expect(form.currentState!.validate(), isTrue);
  });
}
