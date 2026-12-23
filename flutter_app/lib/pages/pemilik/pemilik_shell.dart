import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../widgets/bottom_nav.dart';
import '../../widgets/data_loader.dart';
import '../shared/profil_page.dart';
import 'dashboard_pemilik_page.dart';
import 'kamar_list_page.dart';
import 'pembayaran_list_page.dart';
import 'penghuni_list_page.dart';

/// Shell pemilik: Dashboard · Kamar · Penghuni · Pembayaran · Profil.
/// Bar memakai padding horizontal 8 px (lihat `navGutter`).
class PemilikShell extends StatelessWidget {
  const PemilikShell({super.key});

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
            children: [
              TabVisibility(visible: index == 0, child: const DashboardPemilikPage()),
              TabVisibility(visible: index == 1, child: const KamarListPage(asTab: true)),
              TabVisibility(visible: index == 2, child: const PenghuniListPage(asTab: true)),
              TabVisibility(visible: index == 3, child: const PembayaranListPage(asTab: true)),
              TabVisibility(visible: index == 4, child: const ProfilPage()),
            ],
          ),
        ),
        bottomNavigationBar: RoleBottomNav(
          items: pemilikNav,
          current: index,
          horizontalPadding: true,
          onSelect: (i) => state.tab.value = i,
        ),
      ),
    );
  }
}

/// Scaffold untuk halaman pemilik yang di-push namun tetap menampilkan
/// navigasi pemilik (Daftar Kos, Belum Bayar, daftar per kos).
class OwnerPushedScaffold extends StatelessWidget {
  const OwnerPushedScaffold({super.key, required this.current, required this.child});
  final int current;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: RoleBottomNav(items: pemilikNav, current: current, horizontalPadding: true),
      );
}
