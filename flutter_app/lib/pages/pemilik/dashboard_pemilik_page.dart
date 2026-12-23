import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/pembayaran.dart';
import '../../models/user.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_image.dart';
import '../shared/profil_page.dart';
import '../shared/sewa_lanjutan_page.dart';
import '../shared/tagihan_page.dart';
import 'belum_bayar_page.dart';
import 'pengajuan_page.dart';
import 'kamar_list_page.dart';
import 'kos_form_page.dart';
import 'kos_list_page.dart';
import 'owner_common.dart';

class _DashData {
  const _DashData(this.stats, this.kos, this.fresh, this.pendingRequests, this.openChanges);
  final OwnerDashboard stats;
  final List<OwnedKos> kos;

  /// User dibaca ulang dari DB agar status verifikasi selalu terbaru.
  final AppUser fresh;
  final int pendingRequests;
  final int openChanges;
}

/// Dashboard Pemilik (DSB-1..3): pembayaran bulan ini, kamar kosong/terisi,
/// pengingat belum bayar, kos yang dikelola — semuanya dari data milik sendiri.
class DashboardPemilikPage extends StatelessWidget {
  const DashboardPemilikPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    if (user == null) return const SizedBox.shrink();
    final g = gutter(context);
    return DataLoader<_DashData>(
      deps: [user.id],
      load: () async {
        final db = AppDatabase.instance;
        final fresh = await db.users.findById(user.id) ?? user;
        return _DashData(await db.pembayaran.dashboard(user.id), await db.kos.listOwned(user.id), fresh,
            await db.pengajuan.pendingCount(user.id),
            await db.sewaLanjutan.openCount(user.id));
      },
      builder: (context, data) {
        final s = data.stats;
        final rate = s.totalRooms == 0 ? 0 : (s.occupiedRooms / s.totalRooms * 100).round();
        return ListView(
          padding: EdgeInsets.fromLTRB(g, 12, g, 32),
          children: [
            Row(children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Selamat datang, ${user.nama.split(' ').first}', style: T.s(13, color: AppColors.inkMuted, height: 24)),
                    Text('Ruang kelolamu.', style: T.dashboardTitle()),
                  ]),
                ),
              ),
              InitialsAvatar(name: user.nama, background: AppColors.muted, fontSize: 15),
            ]),
            const SizedBox(height: 20),
            if (data.fresh.statusVerifikasi != Verification.approved) ...[
              OwnerStatusCard(user: data.fresh, compact: true),
              const SizedBox(height: 16),
            ],
            DarkSummaryCard(
              label: 'Pembayaran diterima',
              value: Fmt.rupiah(s.paidTotal),
              icon: 'receipt',
              footer: Row(children: [
                Expanded(child: Text(Fmt.month(s.month), style: T.s(11, color: Colors.white.withValues(alpha: .65)))),
                InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => state.tab.value = 3,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 36),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text('Lihat catatan', style: T.s(11, color: Colors.white)),
                      const SizedBox(width: 8),
                      const AppIcon('arrow', size: 16, color: Colors.white),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: _StatButton(
                  icon: 'bed',
                  value: s.emptyRooms,
                  label: 'Kamar kosong',
                  note: 'Siap ditempati',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const KamarListPage(initialStatus: 'empty'))),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatButton(
                  icon: 'house',
                  value: s.occupiedRooms,
                  label: 'Kamar terisi',
                  note: '$rate% dari ${s.totalRooms} kamar',
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => const KamarListPage(initialStatus: 'occupied'))),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            _ActionRow(
              icon: s.unpaidCount > 0 ? 'bell' : 'check',
              title: s.unpaidCount > 0
                  ? '${s.unpaidCount} penghuni belum bayar'
                  : s.activeResidents == 0
                      ? 'Belum ada penghuni aktif'
                      : 'Tagihan bulan ini lunas',
              text: s.unpaidCount > 0
                  ? '${Fmt.rupiah(s.unpaidTotal)} · ${Fmt.month(s.month)}'
                  : 'Tidak ada sisa tagihan ${Fmt.month(s.month)}.',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BelumBayarPage())),
            ),
            const SizedBox(height: 12),
            if (s.overdueCount > 0) ...[
              _ActionRow(
                icon: 'receipt',
                title: '${s.overdueCount} tagihan bulan sebelumnya belum lunas',
                text: 'Sisa ${Fmt.rupiah(s.overdueTotal)}.',
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const TagihanPage(owner: true, unpaidOnly: true))),
              ),
              const SizedBox(height: 12),
            ],
            _ActionRow(
              icon: data.pendingRequests > 0 ? 'bell' : 'user',
              title: data.pendingRequests > 0
                  ? '${data.pendingRequests} pengajuan sewa menunggu'
                  : 'Tidak ada pengajuan sewa baru',
              text: data.pendingRequests > 0
                  ? 'Terima untuk menahan kamar, lalu catat check-in saat tiba.'
                  : 'Pengajuan dari pencari akan muncul di sini.',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PengajuanPage())),
            ),
            const SizedBox(height: 32),
            Row(children: [
              Expanded(child: Text('Kos yang kamu kelola', style: T.s(21, weight: T.w600, spacing: -.6))),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosListPage())),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Lihat semua', style: T.s(12, color: AppColors.inkMuted)),
                    const SizedBox(width: 4),
                    const AppIcon('arrow', size: 14, color: AppColors.inkMuted),
                  ]),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            if (data.kos.isEmpty)
              EmptyState(
                icon: 'house',
                title: 'Belum ada kos dikelola.',
                message: 'Tambahkan kos pertamamu untuk mulai mencatat kamar, penghuni, dan pembayaran.',
                action: PillButton(
                  label: 'Tambah Kos',
                  icon: 'plus',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosFormPage())),
                ),
              )
            else
              for (final k in data.kos) ...[
                _OwnedKosCard(owned: k),
                const SizedBox(height: 12),
              ],
            const SizedBox(height: 20),
            Text('Kelola keseharian', style: T.s(21, weight: T.w600, spacing: -.6)),
            const SizedBox(height: 12),
            _LinkRow(
              icon: 'house',
              title: 'Daftar Kos',
              text: '${s.kosCount} kos milikmu',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosListPage())),
            ),
            const Divider(),
            _LinkRow(icon: 'bed', title: 'Kamar', text: '${s.totalRooms} kamar di kos milikmu', onTap: () => state.tab.value = 1),
            const Divider(),
            _LinkRow(icon: 'user', title: 'Penghuni', text: '${s.activeResidents} penghuni aktif', onTap: () => state.tab.value = 2),
            const Divider(),
            _LinkRow(icon: 'house', title: 'Kelanjutan Sewa', text: '${data.openChanges} pengajuan perlu ditindaklanjuti',
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SewaLanjutanPage(owner: true)))),
            const Divider(),
            _LinkRow(icon: 'receipt', title: 'Pembayaran', text: 'Catatan sewa bulanan', onTap: () => state.tab.value = 3),
            FootNote('Data milik ${user.nama} · ${Fmt.month(s.month)}'),
          ],
        );
      },
    );
  }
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
              Text(label, style: T.s(12, weight: T.w500)),
              const SizedBox(height: 4),
              Text(note, style: T.s(10, color: AppColors.subtle, height: 20)),
            ]),
          ),
        ),
      );
}

class _OwnedKosCard extends StatelessWidget {
  const _OwnedKosCard({required this.owned});
  final OwnedKos owned;
  @override
  Widget build(BuildContext context) {
    final kos = owned.kos;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: AppColors.borderCard),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showPropertySheet(context, owned),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(
              aspectRatio: 1.9,
              child: Stack(fit: StackFit.expand, children: [
                KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}'),
                Positioned(left: 12, bottom: 12, child: SoftBadge(kos.jenis, background: Colors.white.withValues(alpha: .95))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const AppIcon('pin', size: 14, color: AppColors.subtle),
                  const SizedBox(width: 4),
                  Expanded(child: Text(kos.locationLabel, style: T.s(11, color: AppColors.subtle))),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(child: Text(kos.nama, style: T.s(18, weight: T.w600, spacing: -.4))),
                  const AppIcon('arrow', size: 16),
                ]),
                const SizedBox(height: 12),
                const Divider(color: AppColors.border2),
                const SizedBox(height: 12),
                Text.rich(TextSpan(style: T.s(11, color: AppColors.inkMuted), children: [
                  TextSpan(text: '${owned.totalRooms} kamar'),
                  TextSpan(text: '  /  ', style: T.s(11, color: AppColors.starOff)),
                  TextSpan(text: '${owned.emptyRooms} kosong'),
                  TextSpan(text: '  /  ', style: T.s(11, color: AppColors.starOff)),
                  TextSpan(text: '${owned.occupiedRooms} terisi · ${owned.reservedRooms} reservasi'),
                ])),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.icon, required this.title, required this.text, required this.onTap});
  final String icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 80),
          child: Row(children: [
            IconTile(icon: icon, size: 44, radius: 16, iconSize: 20, background: AppColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: T.s(14, weight: T.w500)),
                const SizedBox(height: 2),
                Text(text, style: T.s(11, color: AppColors.subtle, height: 20)),
              ]),
            ),
            Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle)),
          ]),
        ),
      );
}

/// Baris aksi bergaris (pola kartu pengingat Belum Bayar).
class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.title, required this.text, required this.onTap});
  final String icon;
  final String title;
  final String text;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(23),
          side: const BorderSide(color: Color(0xFFE5E5E5)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(23),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: AppColors.muted, shape: BoxShape.circle),
                child: Center(child: AppIcon(icon, color: AppColors.secondary)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: T.s(13, weight: T.w600)),
                  const SizedBox(height: 4),
                  Text(text, style: T.s(11, color: AppColors.subtle, height: 20)),
                ]),
              ),
              Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle)),
            ]),
          ),
        ),
      );
}
