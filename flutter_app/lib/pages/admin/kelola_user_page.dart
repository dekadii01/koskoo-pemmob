import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/user.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/sheet.dart';

/// Kelola User (ADM-3, ADM-5, ADM-6): cari, filter role/status, detail,
/// aktif/nonaktif, hapus dengan guard relasi; Super Admin dilindungi.
class KelolaUserPage extends StatefulWidget {
  const KelolaUserPage({super.key});
  @override
  State<KelolaUserPage> createState() => _KelolaUserPageState();
}

class _KelolaUserPageState extends State<KelolaUserPage> {
  final _query = TextEditingController();
  String _role = '';
  String _status = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reset() {
    _query.clear();
    setState(() {
      _role = '';
      _status = '';
    });
  }

  Widget _select(String value, List<(String, String)> items, ValueChanged<String> onChanged, String label) => Semantics(
        label: label,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(17)),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isExpanded: true,
              itemHeight: 48,
              icon: const AppIcon('chevron', size: 14, color: AppColors.subtle),
              style: T.s(12, color: AppColors.ink),
              borderRadius: BorderRadius.circular(17),
              dropdownColor: Colors.white,
              items: [for (final i in items) DropdownMenuItem(value: i.$1, child: Text(i.$2))],
              onChanged: (v) => onChanged(v ?? ''),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final admin = state.user;
    if (admin == null) return const SizedBox.shrink();
    final g = gutter(context);
    return DataLoader<List<UserSummary>>(
      deps: [admin.id],
      load: () => AppDatabase.instance.users.listForAdmin(admin.id),
      builder: (context, users) {
        final active = users.where((u) => u.user.isActive).length;
        final q = _query.text.trim().toLowerCase();
        final rows = users
            .where((u) =>
                (q.isEmpty || '${u.user.nama} ${u.user.email}'.toLowerCase().contains(q)) &&
                (_role.isEmpty || u.user.role == _role) &&
                (_status.isEmpty || (_status == 'active' ? u.user.isActive : !u.user.isActive)))
            .toList();
        final filtered = q.isNotEmpty || _role.isNotEmpty || _status.isNotEmpty;
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            PageHeader(
              title: 'Kelola User',
              subtitle: 'Kenali akun di balik setiap cerita.',
              backLabel: 'Kembali ke dashboard admin',
              onBack: () => state.tab.value = 0,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                StatGrid(items: [(users.length, 'Total akun'), (active, 'Aktif'), (users.length - active, 'Nonaktif')]),
                const SizedBox(height: 24),
                SearchField(controller: _query, hint: 'Cari nama atau email…', onChanged: (_) => setState(() {})),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: _select(_role, const [
                      ('', 'Semua role'),
                      (Role.pencari, 'Pencari kos'),
                      (Role.pemilik, 'Pemilik kos'),
                      (Role.admin, 'Super Admin'),
                    ], (v) => setState(() => _role = v), 'Filter role pengguna'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _select(_status, const [('', 'Semua status'), ('active', 'Aktif'), ('inactive', 'Nonaktif')],
                        (v) => setState(() => _status = v), 'Filter status akun'),
                  ),
                ]),
                ResultBar(
                  text: '${rows.length} akun${filtered ? ' ditemukan' : ' terdaftar'}',
                  onReset: filtered ? _reset : null,
                  resetLabel: 'Reset filter',
                ),
                if (rows.isEmpty)
                  EmptyState(
                    icon: 'search',
                    title: 'Akunnya belum ketemu.',
                    message: 'Coba nama atau email lain, atau longgarkan filter.',
                    action: PillButton(label: 'Reset pencarian', height: 44, onPressed: _reset),
                  )
                else
                  for (final u in rows) ...[_UserCard(summary: u), const SizedBox(height: 12)],
                const FootNote('Mengubah status aktif tidak mengubah keputusan verifikasi pemilik.'),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.summary});
  final UserSummary summary;
  @override
  Widget build(BuildContext context) {
    final u = summary.user;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.border2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InitialsAvatar(name: u.nama),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(u.nama, style: T.s(18, weight: T.w600, height: 28, spacing: -.4)),
              Text(u.email, style: T.s(11, color: AppColors.subtle, height: 20)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(Role.label(u.role), style: T.s(12, color: AppColors.secondary, height: 24))),
          StatusBadge(label: u.isActive ? 'Aktif' : 'Nonaktif', strong: u.isActive),
        ]),
        if (u.isAdmin) ...[
          const SizedBox(height: 8),
          Row(children: [
            const AppIcon('shield', size: 14, color: AppColors.subtle),
            const SizedBox(width: 6),
            Text('Akun dilindungi', style: T.s(10, color: AppColors.subtle, height: 20)),
          ]),
        ],
        if (u.isPemilik) ...[
          const SizedBox(height: 8),
          Text('Verifikasi: ${Verification.label(u.statusVerifikasi)}', style: T.s(10, color: AppColors.subtle, height: 20)),
        ],
        const SizedBox(height: 16),
        PillButton(
          label: 'Lihat detail',
          icon: 'arrow',
          variant: PillVariant.secondary,
          height: 44,
          fontSize: 12,
          expand: true,
          onPressed: () => _showUser(context, summary),
        ),
      ]),
    );
  }
}

void _showUser(BuildContext context, UserSummary summary) {
  final u = summary.user;
  showAppSheet<void>(
    context,
    title: 'Detail pengguna',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InitialsAvatar(name: u.nama, size: 52, background: Colors.white, fontSize: 16),
          const SizedBox(height: 16),
          Text(u.nama, style: T.s(22, weight: T.w500, color: AppColors.ink, height: 32, spacing: -.6)),
          const SizedBox(height: 4),
          Text(u.email, style: T.s(12, color: AppColors.inkMuted, height: 24)),
        ]),
      ),
      const SizedBox(height: 20),
      InfoRow(label: 'Role', value: Role.label(u.role)),
      const SizedBox(height: 12),
      InfoRow(label: 'Status akun', value: u.isActive ? 'Aktif' : 'Nonaktif'),
      const SizedBox(height: 12),
      InfoRow(label: 'Terdaftar', value: Fmt.date(u.dibuatPada)),
      if (u.isPemilik) ...[
        const SizedBox(height: 12),
        InfoRow(label: 'Verifikasi pemilik', value: Verification.label(u.statusVerifikasi)),
        const SizedBox(height: 12),
        InfoRow(label: 'Kos dimiliki', value: '${summary.kosCount} kos'),
      ],
      if (u.isPencari) ...[
        const SizedBox(height: 12),
        InfoRow(label: 'Terhubung ke penghuni aktif', value: summary.linkedActive ? 'Ya' : 'Belum'),
      ],
      const SizedBox(height: 20),
      if (u.isAdmin)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(19)),
          child: Text('Akun Super Admin dilindungi dan tidak dapat dinonaktifkan atau dihapus.',
              style: T.s(12, color: AppColors.inkMuted, height: 24)),
        )
      else ...[
        Row(children: [
          Expanded(
            child: PillButton(
              label: u.isActive ? 'Nonaktifkan' : 'Aktifkan',
              expand: true,
              fontSize: 12,
              onPressed: () {
                Navigator.of(ctx).pop();
                _toggle(context, summary);
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PillButton(
              label: 'Hapus User',
              variant: PillVariant.secondary,
              expand: true,
              fontSize: 12,
              onPressed: summary.kosCount > 0
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      _delete(context, summary);
                    },
            ),
          ),
        ]),
        if (summary.kosCount > 0) ...[
          const SizedBox(height: 12),
          Text('Akun masih memiliki ${summary.kosCount} kos sehingga tidak dapat dihapus.',
              style: T.s(11, color: AppColors.inkMuted, height: 24)),
        ],
      ],
    ]),
  );
}

Future<void> _toggle(BuildContext context, UserSummary summary) async {
  final u = summary.user;
  final affected = [
    if (summary.activeResidents > 0) '${summary.activeResidents} penghuni aktif',
    if (summary.reservations > 0) '${summary.reservations} reservasi',
  ].join(' dan ');
  final admin = AppScope.read(context).user!;
  final ok = await showConfirmSheet(
    context,
    title: u.isActive ? 'Nonaktifkan akun?' : 'Aktifkan akun?',
    object: SheetObjectCard(title: u.nama, subtitle: u.email),
    message: u.isActive
        ? 'Akun tidak dapat masuk dan sesi lamanya tidak lagi berlaku. Untuk pemilik, kosnya tidak ditampilkan di pencarian selama akun nonaktif.'
            '${affected.isEmpty ? '' : ' Pemilik ini masih mengelola $affected; check-in, check-out, dan pembayarannya tidak dapat dicatat sampai akun aktif kembali.'}'
        : 'Akun akan aktif kembali. Status verifikasi pemilik tetap mengikuti hasil tinjauan admin.',
    confirmLabel: u.isActive ? 'Nonaktifkan' : 'Aktifkan',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    await AppDatabase.instance.users.setActive(admin.id, u.id, !u.isActive);
    if (context.mounted) AppScope.read(context).bump();
    showToast(u.isActive ? 'Akun dinonaktifkan.' : 'Akun diaktifkan.');
  });
}

Future<void> _delete(BuildContext context, UserSummary summary) async {
  final admin = AppScope.read(context).user!;
  final u = summary.user;
  final ok = await showConfirmSheet(
    context,
    title: 'Hapus pengguna?',
    object: SheetObjectCard(title: u.nama, subtitle: u.email),
    message: u.isPencari
        ? 'Akun dihapus beserta favorit, ulasan, dan riwayat pengajuan sewanya. Hubungan akun ke penghuni dilepas; riwayat penghuni, pembayaran, dan barang tetap tersimpan, dan kamar tidak otomatis kosong. Tindakan ini tidak dapat dibatalkan.'
        : 'Akun dihapus dari daftar pengguna. Tindakan ini tidak dapat dibatalkan.',
    confirmLabel: 'Ya, Hapus',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    await AppDatabase.instance.users.deleteUser(admin.id, u.id);
    if (context.mounted) AppScope.read(context).bump();
    showToast('Pengguna dihapus.');
  });
}
