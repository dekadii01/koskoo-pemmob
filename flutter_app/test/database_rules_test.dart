// Tes aturan data berisiko (PRD bagian 13) memakai SQLite FFI in-memory.
// Jalankan sendiri dengan:
//   flutter test test/database_rules_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:temu_kos/database/app_exception.dart';
import 'package:temu_kos/database/db_helper.dart';
import 'package:temu_kos/database/kamar_dao.dart';
import 'package:temu_kos/database/pembayaran_dao.dart';
import 'package:temu_kos/database/pengajuan_dao.dart';
import 'package:temu_kos/database/penghuni_dao.dart';
import 'package:temu_kos/utils/clock.dart';

late AppDatabase app;

Future<int> userId(String email) async =>
    (await app.db.query('users', where: 'email = ?', whereArgs: [email])).first['id'] as int;
Future<int> kosId(String nama) async =>
    (await app.db.query('kos', where: 'nama = ?', whereArgs: [nama])).first['id'] as int;
Future<int> kamarId(String kos, String nomor) async => (await app.db.rawQuery(
        'SELECT km.id FROM kamar km JOIN kos k ON k.id = km.kos_id WHERE k.nama = ? AND km.nomor = ?', [kos, nomor]))
    .first['id'] as int;
Future<int> penghuniId(String nama) async =>
    (await app.db.query('penghuni', where: 'nama = ?', whereArgs: [nama])).first['id'] as int;

void main() {
  sqfliteFfiInit();

  setUp(() async {
    Clock.nowProvider = () => DateTime.now().toUtc();
    app = await AppDatabase.open(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });

  tearDown(() async => AppDatabase.close());

  test('seed sekali: admin, pemilik pending, penghuni aktif & keluar tersedia', () async {
    final admins = await app.db.query('users', where: "role = 'admin'");
    expect(admins, hasLength(1));
    final pending = await app.db.query('users', where: "status_verifikasi = 'pending'");
    expect(pending, isNotEmpty);
    final past = await app.db.query('penghuni', where: 'tanggal_keluar IS NOT NULL');
    expect(past, isNotEmpty);
  });

  test('menambah penghuni ke kamar terisi ditolak', () async {
    final rani = await userId('rani@temukos.id');
    final a2 = await kamarId('Kos Teduh', 'A2'); // ditempati Komang
    await expectLater(
      () => app.penghuni.create(rani, PenghuniInput(kamarId: a2, nama: 'Uji', noHp: '081299999999', asal: 'Denpasar', tanggalMasuk: Clock.today())),
      throwsA(isA<DataException>()),
    );
    expect((await app.kamar.getOwned(rani, a2)).available, isFalse);
  });

  test('satu akun pencari hanya satu relasi penghuni aktif', () async {
    final rani = await userId('rani@temukos.id');
    final alya = await userId('alya@temukos.id'); // sudah terhubung di A5
    final a1 = await kamarId('Kos Teduh', 'A1');
    await expectLater(
      () => app.penghuni.create(rani,
          PenghuniInput(kamarId: a1, nama: 'Alya Lagi', noHp: '081299999998', asal: 'Bali', tanggalMasuk: Clock.today(), userId: alya)),
      throwsA(isA<DataException>()),
    );
  });

  test('pembayaran ganda penghuni/bulan ditolak', () async {
    final rani = await userId('rani@temukos.id');
    final gede = await penghuniId('Gede Wirawan'); // sudah bayar bulan ini
    await expectLater(
      () => app.pembayaran.create(rani,
          PembayaranInput(penghuniId: gede, bulan: Clock.currentMonth(), jumlah: 1100000, tanggalBayar: Clock.today())),
      throwsA(isA<DataException>()),
    );
  });

  test('hapus kos/kamar/penghuni/user yang terpakai ditolak dengan alasan', () async {
    final rani = await userId('rani@temukos.id');
    final admin = await userId('admin@temukos.id');
    await expectLater(app.kos.delete(rani, await kosId('Kos Teduh')), throwsA(isA<DataException>()));
    await expectLater(app.kamar.delete(rani, await kamarId('Kos Teduh', 'A2')), throwsA(isA<DataException>()));
    await expectLater(app.penghuni.delete(rani, await penghuniId('Bima Pratama')), throwsA(isA<DataException>()));
    await expectLater(app.users.deleteUser(admin, rani), throwsA(isA<DataException>()));
    // Kos tanpa kamar boleh dihapus.
    await app.kos.delete(rani, await kosId('Kos Bukit Asri'));
  });

  test('penghuni keluar → kamar kembali tampil di pencarian', () async {
    final arif = await userId('arif@temukos.id');
    final sari = await penghuniId('Sari Wulandari'); // Kos Ruang B2
    await app.penghuni.checkout(arif, sari, Clock.today());
    final listings = await app.kos.searchable();
    final ruang = listings.firstWhere((l) => l.kos.nama == 'Kos Ruang');
    expect(ruang.emptyRooms.any((r) => r.nomor == 'B2'), isTrue);
    // Riwayat pembayaran tetap ada.
    final payments = await app.db.query('pembayaran', where: 'penghuni_id = ?', whereArgs: [sari]);
    expect(payments, isNotEmpty);
  });

  test('pemilik A tidak dapat membaca data pemilik B', () async {
    final rani = await userId('rani@temukos.id');
    final ruang = await kosId('Kos Ruang'); // milik Arif
    await expectLater(app.kos.getOwned(rani, ruang), throwsA(isA<AccessDenied>()));
    final rooms = await app.kamar.listForOwner(rani);
    expect(rooms.every((r) => r.kosNama != 'Kos Ruang'), isTrue);
  });

  test('kos pemilik pending tidak tampil sampai disetujui', () async {
    final admin = await userId('admin@temukos.id');
    final kadek = await userId('kadek@temukos.id');
    expect((await app.kos.searchable()).any((l) => l.kos.nama == 'Kos Pesisir'), isFalse);
    await app.users.decideOwner(admin, kadek, approve: true);
    expect((await app.kos.searchable()).any((l) => l.kos.nama == 'Kos Pesisir'), isTrue);
  });

  test('satu ulasan per akun/kos; pemilik tidak dapat mengulas', () async {
    final nadia = await userId('nadia@temukos.id');
    final rani = await userId('rani@temukos.id');
    final teduh = await kosId('Kos Teduh');
    final created = await app.ulasan.save(nadia, teduh, 3, 'Ulasan diperbarui ya.');
    expect(created, isFalse); // memperbarui, bukan menambah
    final rows = await app.db.query('ulasan', where: 'user_id = ? AND kos_id = ?', whereArgs: [nadia, teduh]);
    expect(rows, hasLength(1));
    await expectLater(app.ulasan.save(rani, teduh, 5, 'Kos saya bagus.'), throwsA(isA<AccessDenied>()));
  });

  test('admin dilindungi; hapus pencari melepas relasi tanpa mengosongkan kamar', () async {
    final admin = await userId('admin@temukos.id');
    await expectLater(app.users.setActive(admin, admin, false), throwsA(isA<DataException>()));
    final gede = await userId('gede@temukos.id');
    await app.users.deleteUser(admin, gede);
    final p = await app.db.query('penghuni', where: 'nama = ?', whereArgs: ['Gede Wirawan']);
    expect(p.first['user_id'], isNull);
    expect(p.first['tanggal_keluar'], isNull); // kamar tetap terisi
  });

  test('akun nonaktif tidak dapat login', () async {
    await expectLater(app.users.login('yoga@temukos.id', 'temukos123'), throwsA(isA<DataException>()));
    final alya = await app.users.login('ALYA@temukos.id ', 'temukos123');
    expect(alya.isPencari, isTrue);
  });

  test('barang hanya dapat diakses penghuni terkait', () async {
    final alya = await userId('alya@temukos.id');
    final gedeItem = (await app.db.query('barang', where: 'nama = ?', whereArgs: ['Tablet'])).first['id'] as int;
    await expectLater(app.barang.get(alya, gedeItem), throwsA(isA<AccessDenied>()));
    final mine = await app.barang.list(alya);
    expect(mine.every((b) => b.nama != 'Tablet'), isTrue);
  });

  test('nomor kamar unik per kos tanpa membedakan kapitalisasi', () async {
    final rani = await userId('rani@temukos.id');
    final teduh = await kosId('Kos Teduh');
    await expectLater(
      app.kamar.create(rani, teduh, const KamarInput(nomor: ' a1 ', tipe: 'AC', harga: 1000000, fasilitas: [])),
      throwsA(isA<DataException>()),
    );
  });

  group('pengajuan sewa lokal', () {
    PengajuanInput input() =>
        PengajuanInput(nama: 'Dimas Saputra', noHp: '081311112222', asal: 'Bangli', rencanaMasuk: Clock.today());

    test('konfirmasi menahan kamar; hanya check-in membuat penghuni dan tagihan', () async {
      final dimas = await userId('dimas@temukos.id');
      final rani = await userId('rani@temukos.id');
      final a1 = await kamarId('Kos Teduh', 'A1'); // Nadia sudah mengajukan kamar ini (seed)
      final id = await app.pengajuan.create(dimas, a1, input());
      await app.pengajuan.accept(rani, id, Clock.today());
      expect(await app.penghuni.activeTenancy(dimas), isNull);
      expect((await app.kamar.getOwned(rani, a1)).reserved, isTrue);
      expect((await app.kamar.getOwned(rani, a1)).available, isFalse);
      expect(await app.tagihan.list(dimas), isEmpty);
      await expectLater(app.penghuni.create(rani, PenghuniInput(kamarId: a1,
        nama: 'Manual', noHp: '081311112222', asal: 'Bali', tanggalMasuk: Clock.today())), throwsA(isA<DataException>()));
      final penghuniId = await app.pengajuan.checkIn(rani, id);
      final ph = (await app.db.query('penghuni', where: 'id = ?', whereArgs: [penghuniId])).first;
      expect(ph['user_id'], dimas);
      expect(ph['kamar_id'], a1);
      expect(await app.penghuni.activeTenancy(dimas), isNotNull);
      expect((await app.tagihan.list(dimas)).length, 1);
      await expectLater(app.pengajuan.checkIn(rani, id), throwsA(isA<DataException>()));
      final nadia = await userId('nadia@temukos.id');
      final nadiaReq = (await app.pengajuan.mine(nadia)).firstWhere((p) => p.kamarId == a1);
      expect(nadiaReq.status, 'ditolak');
    });

    test('reservasi masa depan tidak bisa check-in; pembatalan melepas kamar', () async {
      final dimas = await userId('dimas@temukos.id');
      final rani = await userId('rani@temukos.id');
      final a1 = await kamarId('Kos Teduh', 'A1');
      final start = Clock.dayOffset(Clock.today(), 7);
      final id = await app.pengajuan.create(dimas, a1, PengajuanInput(
        nama: 'Dimas', noHp: '081311112222', asal: 'Bali', rencanaMasuk: start, durasiBulan: 3));
      await app.pengajuan.accept(rani, id, start);
      final reservation = (await app.pengajuan.mine(dimas)).first;
      expect(reservation.akhirSewa, Clock.addMonths(start, 3));
      await expectLater(app.pengajuan.checkIn(rani, id), throwsA(isA<DataException>()));
      await expectLater(app.pengajuan.create(dimas, await kamarId('Kos Teduh', 'A3'), input()), throwsA(isA<DataException>()));
      await app.pengajuan.cancel(dimas, id);
      expect((await app.kamar.getOwned(rani, a1)).available, isTrue);
      expect(await app.tagihan.list(dimas), isEmpty);
    });

    test('cicilan tetap belum lunas; perubahan harga kamar tidak mengubah tagihan', () async {
      final dimas = await userId('dimas@temukos.id');
      final rani = await userId('rani@temukos.id');
      final a1 = await kamarId('Kos Teduh', 'A1');
      final id = await app.pengajuan.create(dimas, a1, input());
      await app.pengajuan.accept(rani, id, Clock.today());
      final room = await app.kamar.getOwned(rani, a1);
      await app.kamar.update(rani, a1, KamarInput(nomor: room.nomor, tipe: room.tipe,
        harga: room.harga + 100000, fasilitas: room.fasilitas));
      final resident = await app.pengajuan.checkIn(rani, id);
      final bill = (await app.tagihan.list(dimas)).single;
      expect(bill.jumlah, room.harga);
      final payment = await app.pembayaran.create(rani, PembayaranInput(penghuniId: resident,
        bulan: bill.bulan, jumlah: bill.jumlah ~/ 2, tanggalBayar: Clock.today()));
      expect((await app.pembayaran.unpaid(rani)).any((p) => p.id == resident), isTrue);
      expect((await app.tagihan.list(dimas)).single.sisa, bill.jumlah - bill.jumlah ~/ 2);
      await app.pembayaran.update(rani, payment, PembayaranInput(penghuniId: resident,
        bulan: bill.bulan, jumlah: bill.jumlah, tanggalBayar: Clock.today()));
      expect((await app.tagihan.list(dimas)).single.status, 'Lunas');
      expect((await app.pembayaran.unpaid(rani)).any((p) => p.id == resident), isFalse);
      await expectLater(app.pembayaran.update(rani, payment, PembayaranInput(penghuniId: resident,
        bulan: bill.bulan, jumlah: bill.jumlah + 1, tanggalBayar: Clock.today())), throwsA(isA<DataException>()));
      final arif = await userId('arif@temukos.id');
      expect((await app.tagihan.list(arif, owner: true)).any((t) => t.penghuniId == resident), isFalse);
      final nadia = await userId('nadia@temukos.id');
      expect((await app.tagihan.list(nadia)).any((t) => t.penghuniId == resident), isFalse);
      await app.pembayaran.delete(rani, payment);
      expect((await app.tagihan.list(dimas)).single.sisa, bill.jumlah);
    });

    test('check-in terlambat tetap memakai periode kontrak dan riwayat sesudah keluar', () async {
      Clock.nowProvider = () => DateTime.utc(2026, 12, 31);
      final dimas = await userId('dimas@temukos.id');
      final rani = await userId('rani@temukos.id');
      final id = await app.pengajuan.create(dimas, await kamarId('Kos Teduh', 'A1'),
        PengajuanInput(nama: 'Dimas', noHp: '081311112222', asal: 'Bali',
          rencanaMasuk: Clock.today(), durasiBulan: 3));
      await app.pengajuan.accept(rani, id, Clock.today());
      Clock.nowProvider = () => DateTime.utc(2027, 1, 2);
      final resident = await app.pengajuan.checkIn(rani, id);
      final bills = await app.tagihan.list(dimas);
      expect(bills, hasLength(3));
      expect(bills.map((b) => b.mulai), containsAll(['2026-12-31', '2027-01-31', '2027-02-28']));
      expect((await app.tagihan.list(dimas)), hasLength(3)); // idempotent
      await app.penghuni.checkout(rani, resident, Clock.today());
      expect(await app.penghuni.activeTenancy(dimas), isNull);
      expect((await app.tagihan.list(dimas)).single.mulai, '2026-12-31');
      await expectLater(app.penghuni.delete(rani, resident), throwsA(isA<DataException>()));
    });

    test('satu pengajuan menunggu per akun; penghuni aktif tidak bisa mengajukan', () async {
      final nadia = await userId('nadia@temukos.id'); // sudah punya pengajuan menunggu
      final alya = await userId('alya@temukos.id'); // penghuni aktif
      final c1 = await kamarId('Kos Sela', 'C1');
      await expectLater(app.pengajuan.create(nadia, c1, input()), throwsA(isA<DataException>()));
      await expectLater(app.pengajuan.create(alya, c1, input()), throwsA(isA<DataException>()));
    });

    test('kamar terisi & kos pemilik pending ditolak; pemilik lain tidak bisa memutuskan', () async {
      final dimas = await userId('dimas@temukos.id');
      final arif = await userId('arif@temukos.id');
      await expectLater(app.pengajuan.create(dimas, await kamarId('Kos Teduh', 'A2'), input()), throwsA(isA<DataException>()));
      await expectLater(app.pengajuan.create(dimas, await kamarId('Kos Pesisir', 'E1'), input()), throwsA(isA<DataException>()));
      final nadia = await userId('nadia@temukos.id');
      final pending = (await app.pengajuan.mine(nadia)).firstWhere((p) => p.isPending);
      await expectLater(app.pengajuan.accept(arif, pending.id, Clock.today()), throwsA(isA<AccessDenied>()));
    });

    test('rencana masuk di masa lalu ditolak', () async {
      final dimas = await userId('dimas@temukos.id');
      final c1 = await kamarId('Kos Sela', 'C1');
      final past = PengajuanInput(nama: 'Dimas', noHp: '081311112222', asal: 'Bangli', rencanaMasuk: Clock.dayOffset(Clock.today(), -1));
      await expectLater(app.pengajuan.create(dimas, c1, past), throwsA(isA<DataException>()));
    });
  });
}
