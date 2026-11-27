import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../widgets/bottom_nav.dart';
import '../penghuni/kos_saya_page.dart';
import '../shared/profil_page.dart';
import 'beranda_page.dart';
import 'cari_kos_page.dart';
import 'favorit_page.dart';

/// Shell pencari/penghuni/tamu: Beranda · Cari · Kos Saya · Favorit · Profil.
/// Bar utama tanpa padding horizontal (design.md bagian 8).
class PencariShell extends StatelessWidget {
  const PencariShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.read(context);
    return ValueListenableBuilder<int>(
      valueListenable: state.tab,
      builder: (context, index, _) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: index.clamp(0, 4),
            children: const [BerandaPage(), CariKosPage(), KosSayaPage(), FavoritPage(), ProfilPage()],
          ),
        ),
        bottomNavigationBar: RoleBottomNav(
          items: pencariNav,
          current: index,
          horizontalPadding: false,
          onSelect: (i) => state.tab.value = i,
        ),
      ),
    );
  }
}
