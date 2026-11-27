import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/ulasan.dart';
import '../../utils/formatters.dart';
import '../../utils/photo_storage.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_image.dart';
import '../../widgets/sheet.dart';

/// Kelola Kos (ADM-4, ADM-5, ADM-7): semua kos/pemilik/wilayah, status tampil,
/// detail, moderasi ulasan, hapus dengan guard kamar.
class KelolaKosPage extends StatefulWidget {
  const KelolaKosPage({super.key});
  @override
  State<KelolaKosPage> createState() => _KelolaKosPageState();
}

class _KelolaKosPageState extends State<KelolaKosPage> {
  final _query = TextEditingController();
  String _city = '';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _reset() {
    _query.clear();
    setState(() => _city = '');
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final admin = state.user;
    if (admin == null) return const SizedBox.shrink();
    final g = gutter(context);
    return DataLoader<List<AdminKos>>(
      deps: [admin.id],
      load: () => AppDatabase.instance.kos.listForAdmin(admin.id),
      builder: (context, all) {
        final q = _query.text.trim().toLowerCase();
        final rows = all
            .where((k) =>
                (_city.isEmpty || k.kos.kota == _city) &&
                (q.isEmpty || '${k.kos.nama} ${k.kos.alamat} ${k.kos.kota} ${k.owner}'.toLowerCase().contains(q)))
            .toList();
        final filtered = q.isNotEmpty || _city.isNotEmpty;
        final owners = all.map((k) => k.kos.ownerId).toSet().length;
        final reviews = all.fold<int>(0, (s, k) => s + k.reviewCount);
        return ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            PageHeader(
              title: 'Kelola Kos',
              subtitle: 'Jaga kualitas tempat pulang.',
              backLabel: 'Kembali ke dashboard admin',
              onBack: () => state.tab.value = 0,
            ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                StatGrid(items: [(all.length, 'Total kos'), (owners, 'Pemilik'), (reviews, 'Ulasan')]),
                const SizedBox(height: 24),
                SearchField(controller: _query, hint: 'Cari kos, pemilik, atau wilayah…', onChanged: (_) => setState(() {})),
                const SizedBox(height: 12),
                Semantics(
                  label: 'Filter wilayah kos',
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(17)),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _city,
                        isExpanded: true,
                        itemHeight: 48,
                        icon: const AppIcon('chevron', size: 14, color: AppColors.subtle),
                        style: T.s(12, color: AppColors.ink),
                        borderRadius: BorderRadius.circular(17),
                        dropdownColor: Colors.white,
                        items: [
                          const DropdownMenuItem(value: '', child: Text('Semua wilayah Bali')),
                          for (final c in Ref.baliRegions) DropdownMenuItem(value: c, child: Text(c)),
                        ],
                        onChanged: (v) => setState(() => _city = v ?? ''),
                      ),
                    ),
                  ),
                ),
                ResultBar(
                  text: '${rows.length} kos${filtered ? ' ditemukan' : ' terdaftar'}',
                  onReset: filtered ? _reset : null,
                  resetLabel: 'Reset filter',
                ),
                if (rows.isEmpty)
                  EmptyState(
                    icon: filtered ? 'search' : 'house',
                    title: filtered ? 'Kosnya belum ketemu.' : 'Belum ada kos tercatat.',
                    message: filtered ? 'Coba nama kos, pemilik, atau wilayah lainnya.' : 'Kos yang ditambahkan pemilik akan muncul di sini.',
                    action: filtered ? PillButton(label: 'Reset pencarian', height: 44, onPressed: _reset) : null,
                  )
                else
                  for (final k in rows) ...[_AdminKosCard(item: k), const SizedBox(height: 16)],
                const FootNote('Status tampil dihitung dari status pemilik dan kamar kosong.'),
              ]),
            ),
          ],
        );
      },
    );
  }
}

class _AdminKosCard extends StatelessWidget {
  const _AdminKosCard({required this.item});
  final AdminKos item;
  @override
  Widget build(BuildContext context) {
    final kos = item.kos;
    return Container(
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(25), border: Border.all(color: AppColors.border2)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        AspectRatio(
          aspectRatio: 1.8,
          child: Stack(fit: StackFit.expand, children: [
            KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}'),
            Positioned(left: 12, bottom: 12, child: SoftBadge(kos.jenis, background: Colors.white.withValues(alpha: .95))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kos.locationLabel, style: T.s(11, color: AppColors.subtle, height: 20)),
            const SizedBox(height: 4),
            Text(kos.nama, style: T.s(21, weight: T.w600, height: 28, spacing: -.6)),
            const SizedBox(height: 8),
            Row(children: [
              const AppIcon('user', size: 14, color: AppColors.secondary),
              const SizedBox(width: 6),
              Expanded(child: Text(item.owner, style: T.s(12, color: AppColors.secondary, height: 24))),
            ]),
            const SizedBox(height: 12),
            const Divider(color: Color(0xFFE5E5E5)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: Text('${item.totalRooms} kamar · ${item.reviewCount} ulasan', style: T.s(11, color: AppColors.inkMuted))),
              if (item.ratingAvg == null)
                Text('Belum ada rating', style: T.s(11, color: AppColors.inkMuted))
              else ...[
                const AppIcon('star', size: 14, color: AppColors.inkMuted),
                const SizedBox(width: 4),
                Text(Fmt.ratingShort(item.ratingAvg!), style: T.s(11, color: AppColors.inkMuted)),
              ],
            ]),
            const SizedBox(height: 8),
            Text(item.visibilityReason, style: T.s(10, color: AppColors.subtle, height: 20)),
            const SizedBox(height: 16),
            PillButton(
              label: 'Lihat detail',
              icon: 'arrow',
              variant: PillVariant.secondary,
              height: 44,
              fontSize: 12,
              expand: true,
              onPressed: () => _showDetail(context, item),
            ),
          ]),
        ),
      ]),
    );
  }
}

void _showDetail(BuildContext context, AdminKos item) {
  final kos = item.kos;
  showAppSheet<void>(
    context,
    title: 'Detail kos',
    builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(borderRadius: BorderRadius.circular(24), child: AspectRatio(aspectRatio: 1.8, child: KosImage(path: kos.fotoPath))),
      const SizedBox(height: 16),
      Text(kos.nama, style: T.s(23, weight: T.w500, color: AppColors.ink, height: 32, spacing: -.6)),
      const SizedBox(height: 4),
      Text(kos.alamat, style: T.s(12, color: AppColors.inkMuted, height: 24)),
      const SizedBox(height: 20),
      InfoRow(label: 'Pemilik', value: item.owner),
      const SizedBox(height: 12),
      InfoRow(label: 'Tipe kos', value: kos.jenis),
      const SizedBox(height: 12),
      InfoRow(label: 'Wilayah', value: kos.kota),
      const SizedBox(height: 12),
      InfoRow(label: 'Jumlah kamar', value: '${item.totalRooms} kamar · ${item.emptyRooms} kosong'),
      const SizedBox(height: 12),
      InfoRow(label: 'Status tampil', value: item.visibilityReason),
      const SizedBox(height: 24),
      PillButton(
        label: 'Kelola ulasan (${item.reviewCount})',
        icon: 'star',
        expand: true,
        onPressed: () {
          Navigator.of(ctx).pop();
          _showReviews(context, item);
        },
      ),
      const SizedBox(height: 12),
      PillButton(
        label: 'Hapus Kos',
        variant: PillVariant.secondary,
        expand: true,
        onPressed: item.totalRooms > 0
            ? null
            : () {
                Navigator.of(ctx).pop();
                _deleteKos(context, item);
              },
      ),
      if (item.totalRooms > 0) ...[
        const SizedBox(height: 12),
        Text('Kos masih memiliki ${item.totalRooms} kamar sehingga tidak dapat dihapus.', style: T.s(11, color: AppColors.inkMuted, height: 24)),
      ],
    ]),
  );
}

void _showReviews(BuildContext context, AdminKos item) {
  showAppSheet<void>(
    context,
    title: 'Kelola ulasan',
    builder: (ctx) => DataLoader<List<Ulasan>>(
      load: () => AppDatabase.instance.ulasan.forKos(item.kos.id),
      loading: const LoadingView(height: 120),
      builder: (_, reviews) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('${item.kos.nama} · ${reviews.length} ulasan', style: T.s(13, color: AppColors.inkMuted, height: 24)),
        const SizedBox(height: 16),
        if (reviews.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Column(children: [
              Text('Belum ada ulasan.', style: T.s(16, weight: T.w500, color: AppColors.ink)),
              const SizedBox(height: 8),
              Text('Ulasan kos ini akan muncul di sini.', style: T.s(12, color: AppColors.inkMuted, height: 24)),
            ]),
          )
        else
          for (final r in reviews)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.userNama, style: T.s(14, weight: T.w600, color: AppColors.ink)),
                      Text(Fmt.date(r.dibuatPada), style: T.s(10, color: AppColors.subtle, height: 20)),
                    ]),
                  ),
                  const AppIcon('star', size: 14, color: AppColors.ink),
                  const SizedBox(width: 4),
                  Text('${r.rating}', style: T.s(12, color: AppColors.ink)),
                ]),
                const SizedBox(height: 12),
                Text(r.komentar, style: T.s(13, color: AppColors.secondary, height: 24)),
                const SizedBox(height: 4),
                TextLink(
                  label: 'Hapus ulasan',
                  color: AppColors.ink,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _deleteReview(context, item, r);
                  },
                ),
              ]),
            ),
        const SizedBox(height: 8),
        PillButton(
          label: 'Kembali ke detail kos',
          variant: PillVariant.secondary,
          expand: true,
          height: 44,
          fontSize: 12,
          onPressed: () {
            Navigator.of(ctx).pop();
            _showDetail(context, item);
          },
        ),
      ]),
    ),
  );
}

Future<void> _deleteReview(BuildContext context, AdminKos item, Ulasan r) async {
  final admin = AppScope.read(context).user!;
  final ok = await showConfirmSheet(
    context,
    title: 'Hapus ulasan?',
    object: SheetObjectCard(
      title: '${r.userNama} · ${r.rating}/5',
      extra: Padding(padding: const EdgeInsets.only(top: 12), child: Text(r.komentar, style: T.s(13, color: AppColors.inkMuted, height: 24))),
    ),
    message: 'Ulasan akan dihapus dari kos ini dan perhitungan rating diperbarui. Tindakan ini tidak dapat dibatalkan.',
    confirmLabel: 'Hapus Ulasan',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    await AppDatabase.instance.ulasan.adminDelete(admin.id, r.id);
    if (context.mounted) AppScope.read(context).bump();
    showToast('Ulasan dihapus dan rating diperbarui.');
  });
}

Future<void> _deleteKos(BuildContext context, AdminKos item) async {
  final admin = AppScope.read(context).user!;
  final ok = await showConfirmSheet(
    context,
    title: 'Hapus kos?',
    object: SheetObjectCard(title: item.kos.nama, subtitle: '${item.kos.locationLabel} · Tidak memiliki kamar'),
    message: 'Kos beserta ulasan dan favoritnya akan dihapus dari platform. Tindakan ini tidak dapat dibatalkan.',
    confirmLabel: 'Hapus Kos',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    final db = AppDatabase.instance;
    final photo = await db.kos.adminDelete(admin.id, item.kos.id);
    if (photo != null && await db.kos.photoUsage(photo) == 0) await PhotoStorage.deleteIfOwned(photo);
    if (context.mounted) AppScope.read(context).bump();
    showToast('Kos dihapus.');
  });
}
