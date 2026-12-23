import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app/app_state.dart';
import 'app/theme.dart';
import 'pages/auth/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // DM Sans dipaketkan di assets/fonts/, jadi tidak perlu diunduh.
  GoogleFonts.config.allowRuntimeFetching = false;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['DM Sans'], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  await initializeDateFormatting('id_ID');
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(TemuKosApp(state: AppState()));
}

class TemuKosApp extends StatefulWidget {
  const TemuKosApp({super.key, required this.state});
  final AppState state;

  @override
  State<TemuKosApp> createState() => _TemuKosAppState();
}

class _TemuKosAppState extends State<TemuKosApp> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Saat aplikasi kembali aktif, baca ulang user dari SQLite agar akun yang
    // dinonaktifkan/dihapus tidak tetap memperoleh akses (AUTH-5).
    _lifecycle = AppLifecycleListener(onResume: () => widget.state.refreshSession());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: MaterialApp(
        title: 'Koswata',
        debugShowCheckedModeBanner: false,
        navigatorKey: rootNavigatorKey,
        scaffoldMessengerKey: rootMessengerKey,
        theme: buildTheme(),
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID'), Locale('en', 'US')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const SplashPage(),
      ),
    );
  }
}
