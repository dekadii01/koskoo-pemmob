import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import 'app_icon.dart';

class NavItem {
  const NavItem(this.icon, this.label);
  final String icon;
  final String label;
}

const pencariNav = [
  NavItem('house', 'Beranda'),
  NavItem('search', 'Cari'),
  NavItem('house', 'Kos Saya'),
  NavItem('heart', 'Favorit'),
  NavItem('user', 'Profil'),
];
const pemilikNav = [
  NavItem('house', 'Dashboard'),
  NavItem('bed', 'Kamar'),
  NavItem('user', 'Penghuni'),
  NavItem('receipt', 'Pembayaran'),
  NavItem('user', 'Profil'),
];
const adminNav = [
  NavItem('house', 'Dashboard'),
  NavItem('shield', 'Verifikasi'),
  NavItem('user', 'User'),
  NavItem('house', 'Kos'),
  NavItem('user', 'Profil'),
];

/// Navigasi bawah lima kolom sama lebar, item ketiga tepat di tengah.
///
/// [horizontalPadding] false untuk bar utama pencari (0 px); true untuk
/// pemilik/admin (8 px, diperkecil dari 20/24 px atas revisi pengguna).
class RoleBottomNav extends StatelessWidget {
  const RoleBottomNav({
    super.key,
    required this.items,
    required this.current,
    required this.horizontalPadding,
    this.onSelect,
  });

  final List<NavItem> items;
  final int current;
  final bool horizontalPadding;

  /// Default: kembali ke shell dan pindah tab.
  final ValueChanged<int>? onSelect;

  @override
  Widget build(BuildContext context) {
    final pad = horizontalPadding ? navGutter(context) : 0.0;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .95),
        border: const Border(top: BorderSide(color: AppColors.divider)),
      ),
      // BottomNavigationBar minimal 56 px dan sudah memberi ruang 6 px di atas
      // dan bawah isi, sehingga jarak luar 12/16 px dikurangi 6 px.
      padding: EdgeInsets.fromLTRB(
        pad,
        6,
        pad,
        (bottom > 16 ? bottom : 16) - 6,
      ),
      child: MediaQuery.removePadding(
        context: context,
        removeBottom: true,
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.transparent,
          elevation: 0,
          currentIndex: current,
          onTap: onSelect ?? AppScope.read(context).goTab,
          selectedItemColor: _active,
          unselectedItemColor: AppColors.inactive,
          selectedFontSize: 10,
          unselectedFontSize: 10,
          selectedLabelStyle: T.s(10, weight: T.w500, height: 16),
          unselectedLabelStyle: T.s(10, weight: T.w500, height: 16),
          items: [
            for (final item in items)
              BottomNavigationBarItem(
                icon: _icon(item, AppColors.inactive),
                activeIcon: _icon(item, _active),
                label: item.label,
              ),
          ],
        ),
      ),
    );
  }

  static const _active = Color(0xFF111111);

  Widget _icon(NavItem item, Color color) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: AppIcon(item.icon, size: 20, color: color, strokeWidth: 1.7),
  );
}
