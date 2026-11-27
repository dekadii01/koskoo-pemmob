import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_cards.dart';
import '../../widgets/kos_image.dart';
import '../../widgets/sheet.dart';
import 'card_deck.dart';
import 'detail_kos_page.dart';

class _BerandaData {
  const _BerandaData(this.listings, this.favorites);
  final List<KosListing> listings;
  final Set<int> favorites;
}

/// Beranda (CRI-10): sapaan, stack foto, pemilih lokasi (sheet), pilihan kos,
/// kartu checklist, penutup ringan.
class BerandaPage extends StatefulWidget {
  const BerandaPage({super.key});
  @override
  State<BerandaPage> createState() => _BerandaPageState();
}

class _BerandaPageState extends State<BerandaPage> {
  final _deckKey = GlobalKey<CardDeckState>();

  Future<_BerandaData> _load() async {
    final db = AppDatabase.instance;
    final user = AppScope.read(context).user;
    final listings = await db.kos.searchable();
    final favs = user != null && user.isPencari ? await db.favorit.kosIds(user.id) : <int>{};
    return _BerandaData(listings, favs);
  }

  void _openDetail(int kosId) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailKosPage(kosId: kosId)));

  void _showLocations(List<KosListing> listings) {
    final byCity = <String, List<KosListing>>{};
    for (final l in listings) {
      byCity.putIfAbsent(l.kos.kota, () => []).add(l);
    }
    showAppSheet<void>(
      context,
      title: 'Mau tinggal di kota mana?',
      builder: (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text('Mulai dari kotanya, lalu cari kamar yang paling pas buatmu.',
                style: T.s(14, color: AppColors.inkMuted, height: 24)),
          ),
          const SizedBox(height: 20),
          if (byCity.isEmpty)
            Text('Belum ada kos dengan kamar kosong.', style: T.body())
          else
            for (final entry in byCity.entries) ...[
              Builder(builder: (_) {
                final cheapest = entry.value.reduce((a, b) => (a.minPrice ?? 0) <= (b.minPrice ?? 0) ? a : b);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                      side: const BorderSide(color: Color(0xFFE9E9E9)),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _deckKey.currentState?.bringToFront(cheapest.kos.id);
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(width: 60, height: 60, child: KosImage(path: cheapest.kos.fotoPath)),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(entry.key, style: T.s(16, weight: T.w500, color: AppColors.toast, height: 24)),
                              Text('Mulai ${Fmt.rupiah(cheapest.minPrice ?? 0)} / bulan',
                                  style: T.s(12, color: const Color(0xFF909090), height: 20)),
                            ]),
                          ),
                          Transform.rotate(
                            angle: -1.5708,
                            child: const AppIcon('chevron', size: 16, color: Color(0xFF909090)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                );
              }),
            ],
          const SizedBox(height: 12),
          Text('${byCity.length} kota, banyak cerita baru.',
              textAlign: TextAlign.center, style: T.s(11, color: AppColors.subtle2, height: 20)),
        ],
      ),
    );
  }

  void _showChecklist() {
    showAppSheet<void>(
      context,
      title: 'Biar pindahan lebih tenang',
      builder: (_) => const _Checklist(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    final g = gutter(context);
    return DataLoader<_BerandaData>(
      load: _load,
      deps: [user?.id],
      builder: (context, data) => CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(g, 12, g, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: 'Cari kos.\n', style: T.s(24, weight: T.w600, height: 27, spacing: -.9)),
                        TextSpan(
                            text: 'Rasa rumah.',
                            style: T.s(24, weight: T.w600, height: 27, spacing: -.9, color: AppColors.subtle2)),
                      ])),
                    ),
                  ),
                  CircleIconButton(
                    icon: 'bell',
                    label: 'Notifikasi',
                    size: 40,
                    iconSize: 23,
                    background: Colors.transparent,
                    onPressed: () => showAppSheet<void>(
                      context,
                      title: 'Belum ada kabar baru',
                      builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(color: AppColors.canvas, shape: BoxShape.circle),
                          child: const Center(child: AppIcon('check', size: 24, color: AppColors.inkStrong, strokeWidth: 1.7)),
                        ),
                        const SizedBox(height: 12),
                        const Text('Kabar kos dan pengingat akan muncul di sini. Sambil menunggu, yuk cari kamar yang cocok.'),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Semantics(
                    button: true,
                    label: 'Profil kamu',
                    excludeSemantics: true,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => state.tab.value = 4,
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(color: AppColors.canvas, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: user == null
                            ? const AppIcon('user', size: 20, color: Color(0xFF555555))
                            : Text(Fmt.initials(user.nama), style: T.s(14, weight: T.w500, color: const Color(0xFF555555))),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 63, 12, 0),
              child: CardDeck(
                key: _deckKey,
                listings: data.listings,
                favorites: data.favorites,
                onOpen: _openDetail,
                onFavorite: (id) => toggleFavorite(context, id),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(g, 20, g, 28),
              child: Material(
                color: AppColors.muted,
                borderRadius: BorderRadius.circular(19),
                child: InkWell(
                  borderRadius: BorderRadius.circular(19),
                  onTap: () => _showLocations(data.listings),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(children: [
                        const AppIcon('pin', size: 19, color: AppColors.ink),
                        const SizedBox(width: 12),
                        Expanded(child: Text('Mau ngekos di mana?', style: T.s(13, color: AppColors.inkMuted, height: 20))),
                        const AppIcon('chevron', size: 16, color: Color(0xFF909090)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: Row(children: [
                Expanded(child: Text('Pilihan kos', style: T.s(21, weight: T.w600, height: 28, spacing: -.7))),
                TextButton(
                  onPressed: () => state.tab.value = 1,
                  style: TextButton.styleFrom(foregroundColor: AppColors.inkMuted, minimumSize: const Size(44, 40)),
                  child: Text('Lihat semua', style: T.s(12, color: AppColors.inkMuted)),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(g, 16, g, 28),
            sliver: data.listings.isEmpty
                ? SliverToBoxAdapter(
                    child: Text('Belum ada kos dengan kamar kosong saat ini.', style: T.body()),
                  )
                : SliverList.separated(
                    itemCount: data.listings.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final l = data.listings[i];
                      return KosCard(
                        listing: l,
                        saved: data.favorites.contains(l.kos.id),
                        onOpen: () => _openDetail(l.kos.id),
                        onFavorite: () => toggleFavorite(context, l.kos.id),
                      );
                    },
                  ),
          ),
          SliverToBoxAdapter(
            child: Container(
              margin: EdgeInsets.fromLTRB(g, 0, g, 28),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(26)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: Colors.white.withValues(alpha: .8), shape: BoxShape.circle),
                  child: const Center(child: AppIcon('leaf', size: 20, color: AppColors.inkStrong)),
                ),
                const SizedBox(height: 16),
                Text('Kamar baru.\nCerita baru.', style: T.s(24, weight: T.w500, height: 28, spacing: -.8)),
                const SizedBox(height: 12),
                Text('Cari yang cocok, simpan yang kamu suka, lalu kenali tempatnya sebelum pindah.',
                    style: T.s(14, color: AppColors.inkMuted, height: 24)),
                const SizedBox(height: 16),
                PillButton(
                  label: 'Checklist sebelum ngekos',
                  variant: PillVariant.light,
                  height: 44,
                  onPressed: _showChecklist,
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(g, 0, g, 36),
              child: Column(children: [
                const AppIcon('spark', size: 20, color: AppColors.subtle2, strokeWidth: 1.2),
                const SizedBox(height: 8),
                Text('Tempat pulang. Awal cerita.', style: T.s(12, color: AppColors.inkMuted, height: 20)),
                const SizedBox(height: 4),
                Text('Data & foto ilustrasi untuk demo Temu Kos.', style: T.s(10, color: const Color(0xFFABABAB), height: 16)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Checklist extends StatefulWidget {
  const _Checklist();
  @override
  State<_Checklist> createState() => _ChecklistState();
}

class _ChecklistState extends State<_Checklist> {
  static const _items = [
    'Tentukan budget bulanan, termasuk listrik dan biaya tambahan.',
    'Simpan dua atau tiga kos yang paling kamu suka.',
    'Cek kamar, fasilitas, tipe penghuni, dan aturan kos.',
    'Jadwalkan survei dan catat hal yang ingin ditanyakan.',
    'Pastikan kondisi kamar dan kesepakatan sebelum membayar.',
  ];
  final _checked = <int>{};

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Checklist kecil sebelum menemukan tempat pulang baru.'),
      const SizedBox(height: 16),
      for (var i = 0; i < _items.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: AppColors.muted,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => setState(() => _checked.contains(i) ? _checked.remove(i) : _checked.add(i)),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: Checkbox(
                        value: _checked.contains(i),
                        activeColor: AppColors.inkStrong,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        onChanged: (_) => setState(() => _checked.contains(i) ? _checked.remove(i) : _checked.add(i)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(_items[i], style: T.s(13, color: AppColors.secondary, height: 24))),
                ]),
              ),
            ),
          ),
        ),
    ]);
  }
}
