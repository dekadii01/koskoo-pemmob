import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'kamar_list_page.dart';
import 'kos_form_page.dart';

/// Pilihan kos milik pemilik untuk pemilih kos di daftar.
List<SelectOption<int?>> kosFilterOptions(List<OwnedKos> kos) => [
      const SelectOption<int?>(null, 'Semua kos'),
      for (final k in kos) SelectOption<int?>(k.kos.id, k.kos.nama),
    ];

/// Tombol kembali halaman pemilik: tab → Dashboard, halaman di-push → pop.
VoidCallback ownerBack(BuildContext context, bool asTab) =>
    asTab ? () => AppScope.read(context).tab.value = 0 : () => Navigator.of(context).maybePop();

/// Empty state "Kos tidak tersedia" untuk filter kos yang bukan milik akun.
class KosUnavailable extends StatelessWidget {
  const KosUnavailable({super.key, this.message = 'Pilih kos yang kamu kelola untuk melihat datanya.'});
  final String message;
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: 'house',
        title: 'Kos tidak tersedia.',
        message: message,
        action: PillButton(label: 'Kembali', onPressed: () => Navigator.of(context).maybePop()),
      );
}

/// Ringkasan kos (kamar + aksi ubah/hapus) dalam bottom sheet.
Future<void> showPropertySheet(BuildContext context, OwnedKos owned) {
  final user = AppScope.read(context).user!;
  return showAppSheet<void>(
    context,
    title: owned.kos.nama,
    builder: (ctx) => DataLoader<List<Kamar>>(
      load: () => AppDatabase.instance.kamar.listForOwner(user.id, kosId: owned.kos.id),
      loading: const LoadingView(height: 120),
      builder: (_, rooms) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(owned.kos.alamat, style: T.s(13, color: AppColors.inkMuted, height: 24)),
        const SizedBox(height: 16),
        if (rooms.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Text('Belum ada kamar di kos ini.', style: T.body()),
          )
        else
          for (final r in rooms)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(19)),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Kamar ${r.nomor}', style: T.s(14, weight: T.w500, color: AppColors.ink)),
                    const SizedBox(height: 4),
                    Text(r.fasilitas.isEmpty ? Fmt.rupiah(r.harga) : r.fasilitas.join(' · '),
                        style: T.s(11, color: AppColors.inkMuted, height: 20)),
                  ]),
                ),
                const SizedBox(width: 12),
                Text(r.occupied ? 'Terisi' : 'Kosong', style: T.s(12, color: AppColors.ink, height: 24)),
              ]),
            ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: PillButton(
              label: 'Lihat kamar',
              icon: 'bed',
              expand: true,
              fontSize: 12,
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => KamarListPage(kosId: owned.kos.id)));
              },
            ),
          ),
          const SizedBox(width: 8),
          PillButton(
            label: 'Ubah',
            icon: 'pencil',
            variant: PillVariant.secondary,
            fontSize: 12,
            onPressed: () {
              Navigator.of(ctx).pop();
              Navigator.of(context).push(MaterialPageRoute(builder: (_) => KosFormPage(kosId: owned.kos.id)));
            },
          ),
        ]),
        const SizedBox(height: 12),
        PillButton(
          label: 'Hapus Kos',
          variant: PillVariant.secondary,
          expand: true,
          onPressed: rooms.isNotEmpty
              ? null
              : () async {
                  Navigator.of(ctx).pop();
                  await confirmDeleteKos(context, owned.kos);
                },
        ),
        if (rooms.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Kos masih memiliki ${rooms.length} kamar sehingga tidak dapat dihapus.',
              style: T.s(11, color: AppColors.inkMuted, height: 22)),
        ],
      ]),
    ),
  );
}

/// Hapus kos milik pemilik dengan konfirmasi; guard kamar di DAO (KOS-3).
Future<void> confirmDeleteKos(BuildContext context, Kos kos) async {
  final user = AppScope.read(context).user!;
  final ok = await showConfirmSheet(
    context,
    title: 'Hapus kos?',
    object: SheetObjectCard(title: kos.nama, subtitle: '${kos.locationLabel} · Tidak memiliki kamar'),
    message: 'Kos beserta favorit dan ulasannya akan dihapus. Tindakan ini tidak dapat dibatalkan.',
    confirmLabel: 'Hapus Kos',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    final db = AppDatabase.instance;
    final photo = await db.kos.delete(user.id, kos.id);
    if (photo != null && await db.kos.photoUsage(photo) == 0) await PhotoStorage.deleteIfOwned(photo);
    if (context.mounted) AppScope.read(context).bump();
    showToast('Kos dihapus.');
  });
}
