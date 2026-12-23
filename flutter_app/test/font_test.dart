import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:temu_kos/app/theme.dart';

void main() {
  testWidgets('14.7 semua bobot DM Sans tersedia tanpa internet', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    addTearDown(() => GoogleFonts.config.allowRuntimeFetching = true);
    await tester.runAsync(() async {
      for (final weight in [FontWeight.w400, T.w500, T.w600, T.w700]) {
        T.s(14, weight: weight);
      }
      buildTheme();
      // Gagal bila salah satu berkas tidak ada di assets/fonts/.
      await GoogleFonts.pendingFonts();
      expect(await rootBundle.loadString('assets/fonts/OFL.txt'), contains('SIL OPEN FONT LICENSE'));
    });
  });
}
