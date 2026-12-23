import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../widgets/bottom_nav.dart';
import '../../widgets/data_loader.dart';
import '../shared/profil_page.dart';
import 'admin_dashboard_page.dart';
import 'kelola_kos_page.dart';
import 'kelola_user_page.dart';
import 'verifikasi_page.dart';

/// Shell Super Admin: Dashboard · Verifikasi · User · Kos · Profil.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key});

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
              TabVisibility(visible: index == 0, child: const AdminDashboardPage()),
              TabVisibility(visible: index == 1, child: const VerifikasiPage()),
              TabVisibility(visible: index == 2, child: const KelolaUserPage()),
              TabVisibility(visible: index == 3, child: const KelolaKosPage()),
              TabVisibility(visible: index == 4, child: const ProfilPage()),
            ],
          ),
        ),
        bottomNavigationBar: RoleBottomNav(
          items: adminNav,
          current: index,
          horizontalPadding: true,
          onSelect: (i) => state.tab.value = i,
        ),
      ),
    );
  }
}
