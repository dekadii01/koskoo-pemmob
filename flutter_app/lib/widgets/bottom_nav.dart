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
      padding: EdgeInsets.fromLTRB(pad, 12, pad, bottom > 16 ? bottom : 16),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Center(
                heightFactor: 1,
                child: _NavButton(
                  item: items[i],
                  active: i == current,
                  onTap: () => (onSelect ?? AppScope.read(context).goTab)(i),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.active, required this.onTap});
  final NavItem item;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF111111) : AppColors.inactive;
    return Semantics(
      button: true,
      selected: active,
      label: item.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(item.icon, size: 20, color: color, strokeWidth: 1.7),
              const SizedBox(height: 4),
              Text(item.label, maxLines: 1, style: T.s(10, weight: T.w500, color: color, height: 16)),
            ],
          ),
        ),
      ),
    );
  }
}
