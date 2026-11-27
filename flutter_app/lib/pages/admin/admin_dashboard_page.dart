import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/user_dao.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';

/// Dashboard Super Admin (ADM-1): user per role, jumlah kos, pemilik
/// terverifikasi, antrean verifikasi.
class AdminDashboardPage extends StatelessWidget {
  const AdminDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    if (user == null) return const SizedBox.shrink();
    final g = gutter(context);
    return DataLoader<AdminStats>(
      deps: [user.id],
      load: () => AppDatabase.instance.users.adminStats(user.id),
      builder: (context, s) => ListView(
        padding: EdgeInsets.fromLTRB(g, 12, g, 32),
        children: [
          Row(children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Selamat datang, Admin', style: T.s(13, color: AppColors.inkMuted, height: 24)),
                  Text('Pantau Temu Kos.', style: T.dashboardTitle()),
                ]),
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(color: AppColors.muted, shape: BoxShape.circle),
              child: const Center(child: AppIcon('shield', size: 24, color: AppColors.secondary)),
            ),
          ]),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: AppColors.inkStrong, borderRadius: BorderRadius.circular(28)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text('Pengguna terdaftar', style: T.s(12, color: Colors.white.withValues(alpha: .65)))),
                AppIcon('user', color: Colors.white.withValues(alpha: .65)),
              ]),
              const SizedBox(height: 16),
              Text.rich(TextSpan(children: [
                TextSpan(text: Fmt.twoDigits(s.total), style: T.s(44, weight: T.w500, color: Colors.white, height: 48, spacing: -1.5)),
                TextSpan(text: '  akun', style: T.s(13, color: Colors.white.withValues(alpha: .65))),
              ])),
              const SizedBox(height: 20),
              Container(height: 1, color: Colors.white.withValues(alpha: .15)),
              const SizedBox(height: 16),
              // Rincian role: kiri rata kiri, tengah rata tengah, kanan rata kanan (design.md).
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _roleStat(s.pencari, 'Pencari', CrossAxisAlignment.start),
                _roleStat(s.pemilik, 'Pemilik', CrossAxisAlignment.center),
                _roleStat(s.admin, 'Admin', CrossAxisAlignment.end),
              ]),
            ]),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: _StatButton(
                icon: 'house',
                value: s.kos,
                label: 'Kos terdaftar',
                note: 'Di seluruh wilayah Bali',
                onTap: () => state.tab.value = 3,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatButton(
                icon: 'shield',
                value: s.approvedOwners,
                label: 'Pemilik terverifikasi',
                note: 'Akun sudah disetujui',
                onTap: () => state.tab.value = 1,
              ),
            ),
          ]),
          const SizedBox(height: 16),
          Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(23), side: const BorderSide(color: Color(0xFFE5E5E5))),
            child: InkWell(
              borderRadius: BorderRadius.circular(23),
              onTap: () => state.tab.value = 1,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: const BoxDecoration(color: AppColors.muted, shape: BoxShape.circle),
                    child: Center(child: AppIcon(s.pendingOwners > 0 ? 'bell' : 'check', color: AppColors.secondary)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.pendingOwners > 0 ? '${s.pendingOwners} pemilik menunggu verifikasi' : 'Tidak ada antrean verifikasi',
                          style: T.s(13, weight: T.w600, height: 24)),
                      Text(s.pendingOwners > 0 ? 'Tinjau akun pemilik yang baru mendaftar.' : 'Semua pengajuan pemilik sudah ditinjau.',
                          style: T.s(11, color: AppColors.subtle, height: 20)),
                    ]),
                  ),
                  Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Text('Kelola platform', style: T.s(21, weight: T.w600, spacing: -.6)),
          const SizedBox(height: 12),
          _link('shield', 'Verifikasi Pemilik', '${s.pendingOwners} akun menunggu ditinjau', () => state.tab.value = 1),
          const Divider(),
          _link('user', 'Kelola User', '${s.total} akun dari semua role', () => state.tab.value = 2),
          const Divider(),
          _link('house', 'Kelola Kos', '${s.kos} kos di platform', () => state.tab.value = 3),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(padding: EdgeInsets.only(top: 2), child: AppIcon('shield', color: AppColors.inkMuted)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s.active} akun aktif di platform', style: T.s(13, weight: T.w500, height: 24)),
                  const SizedBox(height: 4),
                  Text('Pemilik yang menunggu verifikasi dapat masuk, tetapi kosnya belum ditampilkan di pencarian.',
                      style: T.s(11, color: AppColors.subtle, height: 24)),
                ]),
              ),
            ]),
          ),
          const FootNote('Temu Kos · Ringkasan Super Admin'),
        ],
      ),
    );
  }

  Widget _roleStat(int value, String label, CrossAxisAlignment align) => Column(crossAxisAlignment: align, children: [
        Text(Fmt.twoDigits(value),
            style: T.s(23, weight: T.w500, color: Colors.white, height: 32).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
        const SizedBox(height: 2),
        Text(label, style: T.s(10, color: Colors.white.withValues(alpha: .6), height: 20)),
      ]);

  Widget _link(String icon, String title, String text, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Row(children: [
            IconTile(icon: icon, size: 44, radius: 16, iconSize: 20, background: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: T.s(14, weight: T.w500, height: 24)),
                Text(text, style: T.s(11, color: AppColors.subtle, height: 20)),
              ]),
            ),
            Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle)),
          ]),
        ),
      );
}

class _StatButton extends StatelessWidget {
  const _StatButton({required this.icon, required this.value, required this.label, required this.note, required this.onTap});
  final String icon;
  final int value;
  final String label;
  final String note;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(23),
        child: InkWell(
          borderRadius: BorderRadius.circular(23),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                AppIcon(icon, color: AppColors.subtle),
                const Spacer(),
                const AppIcon('arrow', size: 14, color: AppColors.subtle),
              ]),
              const SizedBox(height: 16),
              Text(Fmt.twoDigits(value), style: T.s(32, weight: T.w500, height: 40, spacing: -1)),
              const SizedBox(height: 4),
              Text(label, style: T.s(12, weight: T.w500, height: 20)),
              const SizedBox(height: 4),
              Text(note, style: T.s(10, color: AppColors.subtle, height: 20)),
            ]),
          ),
        ),
      );
}
