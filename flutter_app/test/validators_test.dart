// Tes unit validator & formatter. Disiapkan, BELUM dijalankan (preferensi
// pengguna: tidak ada pengecekan otomatis). Jalankan manual: flutter test
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:temu_kos/utils/clock.dart';
import 'package:temu_kos/utils/formatters.dart';
import 'package:temu_kos/utils/password.dart';
import 'package:temu_kos/utils/validators.dart';

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID'));

  setUp(() => Clock.nowProvider = () => DateTime.utc(2026, 11, 26, 20)); // 27 Nov 2026 04:00 WITA

  test('hari ini mengikuti Asia/Makassar (UTC+8)', () {
    expect(Clock.today(), '2026-11-27');
    expect(Clock.currentMonth(), '2026-11');
    expect(Clock.monthOffset('2026-01', -1), '2025-12');
    expect(Clock.monthOffset('2026-11', 2), '2027-01');
  });

  test('email dinormalisasi dan divalidasi', () {
    expect(V.normalizeEmail('  Alya@TemuKos.ID '), 'alya@temukos.id');
    expect(V.email('bukan-email'), isNotNull);
    expect(V.email('nama@email.com'), isNull);
  });

  test('password minimal 6 karakter', () {
    expect(V.password('12345'), isNotNull);
    expect(V.password('123456'), isNull);
  });

  test('nomor HP 10–14 digit setelah normalisasi', () {
    expect(V.phone('0812-3456-7890'), isNull);
    expect(V.phone('+62 812 3456 7890'), isNull);
    expect(V.phone('08123'), isNotNull);
    expect(V.phone('08123abc456'), isNotNull);
  });

  test('Rupiah bulat > 0 dan ≤ 1 miliar', () {
    expect(V.rupiah('0'), isNotNull);
    expect(V.rupiah('1200000'), isNull);
    expect(V.rupiah('1000000001'), isNotNull);
    expect(V.rupiah('12.5'), isNotNull);
  });

  test('tanggal tidak boleh di masa depan', () {
    expect(V.pastOrToday('2026-11-27'), isNull);
    expect(V.pastOrToday('2026-11-28'), isNotNull);
    expect(V.pastOrToday('2026-02-30'), isNotNull);
  });

  test('periode sewa YYYY-MM', () {
    expect(V.month('2026-11'), isNull);
    expect(V.month('2026-13'), isNotNull);
    expect(V.month('1999-12'), isNotNull);
  });

  test('titik lokasi dibatasi wilayah Bali', () {
    expect(V.validPoint(-8.6854, 115.2322), isTrue);
    expect(V.validPoint(-6.2, 106.8), isFalse); // Jakarta
  });

  test('format Rupiah dan tanggal Indonesia', () {
    expect(Fmt.rupiah(1500000), 'Rp 1.500.000');
    expect(Fmt.date('2026-11-27'), '27 Nov 2026');
    expect(Fmt.initials('Alya Putri'), 'AP');
  });

  test('hash password memakai salt dan dapat diverifikasi', () {
    final salt = PasswordHasher.newSalt();
    final hash = PasswordHasher.hash('rahasia123', salt);
    expect(hash, isNot(contains('rahasia123')));
    expect(PasswordHasher.verify('rahasia123', salt, hash), isTrue);
    expect(PasswordHasher.verify('salah', salt, hash), isFalse);
    expect(PasswordHasher.hash('rahasia123', PasswordHasher.newSalt()), isNot(hash));
  });
}
