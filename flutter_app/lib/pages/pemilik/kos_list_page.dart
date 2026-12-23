import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_image.dart';
import 'kamar_list_page.dart';
import 'kos_form_page.dart';
import 'owner_common.dart';
import 'pemilik_shell.dart';

/// Daftar Kos milik pemilik (KOS-1, KOS-2): ringkasan, pencarian, urutan.
class KosListPage extends StatefulWidget {
  const KosListPage({super.key});
  @override
  State<KosListPage> createState() => _KosListPageState();
}

class _KosListPageState extends State<KosListPage> {
  final _query = TextEditingController();
  String _sort = 'name';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final g = gutter(context);
    return OwnerPushedScaffold(
      current: 0,
      child: DataLoader<List<OwnedKos>>(
        deps: [user.id],
        load: () => AppDatabase.instance.kos.listOwned(user.id),
        builder: (context, all) {
          final q = _query.text.trim().toLowerCase();
          final rows = all
              .where((o) => q.isEmpty || '${o.kos.nama} ${o.kos.alamat} ${o.kos.locationLabel}'.toLowerCase().contains(q))
              .toList()
            ..sort((a, b) => _sort == 'vacant'
                ? (b.emptyRooms.compareTo(a.emptyRooms) != 0
                    ? b.emptyRooms.compareTo(a.emptyRooms)
                    : a.kos.nama.toLowerCase().compareTo(b.kos.nama.toLowerCase()))
                : a.kos.nama.toLowerCase().compareTo(b.kos.nama.toLowerCase()));
          final totalRooms = all.fold<int>(0, (s, o) => s + o.totalRooms);
          final emptyRooms = all.fold<int>(0, (s, o) => s + o.emptyRooms);
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PageHeader(
                title: 'Daftar Kos',
                subtitle: 'Semua tempat yang kamu kelola.',
                backLabel: 'Kembali ke dashboard pemilik',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  StatGrid(items: [(all.length, 'Kos dikelola'), (totalRooms, 'Total kamar'), (emptyRooms, 'Kamar kosong')]),
                  const SizedBox(height: 20),
                  PillButton(
                    label: 'Tambah Kos',
                    icon: 'plus',
                    expand: true,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosFormPage())),
                  ),
                  const SizedBox(height: 20),
                  SearchField(controller: _query, hint: 'Cari nama kos atau alamat…', onChanged: (_) => setState(() {})),
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Text('${rows.length} kos${q.isNotEmpty ? ' ditemukan' : ' milikmu'}', style: T.meta()),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.only(left: 16, right: 10),
                      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(99)),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _sort,
                          isDense: true,
                          itemHeight: 48,
                          icon: const Padding(
                            padding: EdgeInsets.only(left: 6),
                            child: AppIcon('chevron', size: 14, color: AppColors.subtle),
                          ),
                          style: T.s(11, color: AppColors.ink),
                          borderRadius: BorderRadius.circular(18),
                          dropdownColor: Colors.white,
                          items: const [
                            DropdownMenuItem(value: 'name', child: Text('Nama kos A–Z')),
                            DropdownMenuItem(value: 'vacant', child: Text('Kamar kosong terbanyak')),
                          ],
                          onChanged: (v) => setState(() => _sort = v ?? 'name'),
                        ),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  if (rows.isEmpty)
                    EmptyState(
                      icon: q.isNotEmpty ? 'search' : 'house',
                      title: q.isNotEmpty ? 'Kosnya belum ketemu.' : 'Belum ada kos dikelola.',
                      message: q.isNotEmpty
                          ? 'Coba nama kos, alamat, atau wilayah lainnya.'
                          : 'Daftar kos milikmu akan muncul di sini.',
                      action: q.isNotEmpty
                          ? PillButton(label: 'Reset pencarian', height: 44, onPressed: () => setState(_query.clear))
                          : null,
                    )
                  else
                    for (final o in rows) ...[_KosCard(owned: o), const SizedBox(height: 16)],
                  FootNote('Kos milik ${user.nama}'),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KosCard extends StatelessWidget {
  const _KosCard({required this.owned});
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          label: 'Lihat ringkasan ${kos.nama}',
          child: GestureDetector(
            onTap: () => showPropertySheet(context, owned),
            child: AspectRatio(
              aspectRatio: 1.65,
              child: Stack(fit: StackFit.expand, children: [
                KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}'),
                Positioned(left: 12, bottom: 12, child: SoftBadge(kos.jenis, background: Colors.white.withValues(alpha: .95))),
              ]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const AppIcon('pin', size: 14, color: AppColors.subtle),
              const SizedBox(width: 4),
              Expanded(child: Text(kos.locationLabel, style: T.s(11, color: AppColors.subtle, height: 20))),
            ]),
            const SizedBox(height: 4),
            Text(kos.nama, style: T.s(21, weight: T.w600, height: 28, spacing: -.6)),
            const SizedBox(height: 4),
            Text(kos.alamat, style: T.s(12, color: AppColors.inkMuted, height: 24)),
            const SizedBox(height: 16),
            const Divider(color: Color(0xFFE5E5E5)),
            const SizedBox(height: 16),
            IntrinsicHeight(
              child: Row(children: [
                for (final (i, stat) in [
                  (owned.totalRooms, 'Total kamar'),
                  (owned.emptyRooms, 'Kosong'),
                  (owned.occupiedRooms, 'Terisi'),
                  if (owned.reservedRooms > 0) (owned.reservedRooms, 'Reservasi'),
                ].indexed) ...[
                  if (i > 0) const VerticalDivider(width: 1, color: Color(0xFFE5E5E5)),
                  Expanded(
                    child: Column(children: [
                      Text(Fmt.twoDigits(stat.$1), style: T.s(21, weight: T.w500, height: 28, spacing: -.5)),
                      const SizedBox(height: 4),
                      Text(stat.$2, style: T.s(10, color: AppColors.subtle, height: 20)),
                    ]),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: PillButton(
                  label: 'Lihat kamar',
                  icon: 'bed',
                  height: 44,
                  fontSize: 12,
                  expand: true,
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute(builder: (_) => KamarListPage(kosId: kos.id))),
                ),
              ),
              const SizedBox(width: 8),
              PillButton(
                label: 'Ubah',
                icon: 'pencil',
                variant: PillVariant.secondary,
                height: 44,
                fontSize: 12,
                semanticLabel: 'Ubah ${kos.nama}',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => KosFormPage(kosId: kos.id))),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}
