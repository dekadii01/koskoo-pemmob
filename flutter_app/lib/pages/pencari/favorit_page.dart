import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_cards.dart';
import 'detail_kos_page.dart';

/// Favorit (CRI-6, CRI-7): kos tersimpan milik akun pencari.
class FavoritPage extends StatelessWidget {
  const FavoritPage({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    final g = gutter(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(g, 12, g, 32),
      children: [
        Semantics(
          header: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Favorit', style: T.tabTitle()),
            const SizedBox(height: 4),
            Text('Pilihan yang ingin kamu lihat lagi.', style: T.subtitle()),
          ]),
        ),
        const SizedBox(height: 20),
        if (user == null)
          EmptyState(
            large: true,
            icon: 'heart',
            title: 'Simpan dulu,\npilih nanti.',
            message: 'Masuk ke akun pencari agar kos yang kamu suka tersimpan dan siap dipertimbangkan lagi.',
            action: PillButton(
              label: 'Masuk ke akun',
              icon: 'user',
              onPressed: () => promptLogin(context, message: 'Masuk untuk menyimpan dan melihat kos favoritmu.'),
            ),
            secondary: TextLink(label: 'Jelajahi kos dulu', onTap: () => state.tab.value = 1, color: AppColors.inkMuted),
          )
        else
          DataLoader<(List<KosListing>, Set<int>)>(
            deps: [user.id],
            load: () async {
              final db = AppDatabase.instance;
              final ids = await db.favorit.kosIds(user.id);
              final rows = await db.kos.listListings(onlyPublic: false, ids: ids);
              return (rows, ids);
            },
            builder: (context, data) {
              final rows = data.$1;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(
                  liveRegion: true,
                  child: Text(rows.isEmpty ? 'Belum ada kos tersimpan' : '${rows.length} kos tersimpan',
                      style: T.subtitle()),
                ),
                const SizedBox(height: 16),
                if (rows.isEmpty)
                  EmptyState(
                    large: true,
                    icon: 'heart',
                    title: 'Simpan dulu,\npilih nanti.',
                    message:
                        'Ketuk hati pada kos yang kamu suka. Semuanya akan terkumpul di sini, siap kamu pertimbangkan lagi.',
                    action: PillButton(label: 'Cari Kos', icon: 'search', onPressed: () => state.tab.value = 1),
                  )
                else ...[
                  for (final l in rows) ...[
                    KosCard(
                      listing: l,
                      saved: true,
                      note: !l.isPublic
                          ? 'Kos sedang tidak tampil di pencarian. Kamu tetap bisa menyimpannya.'
                          : !l.hasEmptyRoom
                              ? 'Kamar sedang penuh. Kamu tetap bisa menyimpan kos ini.'
                              : null,
                      onOpen: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => DetailKosPage(kosId: l.kos.id))),
                      onFavorite: () => toggleFavorite(context, l.kos.id),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const SizedBox(height: 8),
                  PillButton(
                    label: 'Temukan pilihan lain',
                    icon: 'search',
                    variant: PillVariant.secondary,
                    expand: true,
                    onPressed: () => state.tab.value = 1,
                  ),
                ],
              ]);
            },
          ),
      ],
    );
  }
}
