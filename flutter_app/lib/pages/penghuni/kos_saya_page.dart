import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_image.dart';
import '../pencari/contact_sheet.dart';
import '../pencari/detail_kos_page.dart';
import 'barang_list_page.dart';

/// Kos Saya (BRG-7): selalu ada di shell pencari. Penghuni aktif melihat kos &
/// kamarnya; pencari belum terhubung atau tamu mendapat empty state.
class KosSayaPage extends StatelessWidget {
  const KosSayaPage({super.key});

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
            Text('Kos Saya', style: T.tabTitle()),
            const SizedBox(height: 4),
            Text('Sudut nyaman untuk keseharianmu.', style: T.subtitle()),
          ]),
        ),
        const SizedBox(height: 20),
        if (user == null) ...[
          EmptyState(
            large: true,
            icon: 'house',
            title: 'Masuk untuk melihat\nkos yang kamu tempati.',
            message: 'Informasi tempat tinggal hanya tersedia untuk akun yang terhubung sebagai penghuni aktif.',
            action: PillButton(
              label: 'Masuk ke akun',
              icon: 'user',
              onPressed: () => promptLogin(context, message: 'Masuk dengan akun pencari yang terhubung sebagai penghuni.'),
            ),
          ),
          const SizedBox(height: 16),
          Center(child: TextLink(label: 'Jelajahi kos terlebih dahulu', onTap: () => state.tab.value = 1, size: 12, color: AppColors.inkMuted)),
        ] else
          DataLoader<TenancyDetail?>(
            deps: [user.id],
            load: () => AppDatabase.instance.penghuni.tenancyDetail(user.id),
            builder: (context, detail) => detail == null ? _notLinked(state) : _Linked(detail: detail),
          ),
      ],
    );
  }

  Widget _notLinked(AppState state) => Column(children: [
        EmptyState(
          large: true,
          icon: 'house',
          title: 'Belum terhubung\nke tempat pulang.',
          message:
              'Sudah tinggal di kos? Minta pemilik menghubungkan akunmu ke data penghuni aktif. Info kos dan kamarmu akan muncul di sini.',
          action: PillButton(label: 'Cari Kos', icon: 'search', onPressed: () => state.tab.value = 1),
        ),
        const SizedBox(height: 20),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            'Pemilik menghubungkan akunmu melalui data penghuni. Kamu tidak perlu membuat akun baru.',
            textAlign: TextAlign.center,
            style: T.s(11, color: AppColors.subtle2, height: 24),
          ),
        ),
      ]);
}

class _Linked extends StatelessWidget {
  const _Linked({required this.detail});
  final TenancyDetail detail;

  @override
  Widget build(BuildContext context) {
    final kos = detail.kos;
    final kamar = detail.kamar;
    final p = detail.penghuni;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(27),
        child: AspectRatio(
          aspectRatio: 1.13,
          child: Stack(fit: StackFit.expand, children: [
            KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}'),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xCC000000), Color(0x00000000)],
                  stops: [0, .6],
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 16,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .9),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: .5)),
                ),
                child: Text('Penghuni aktif', style: T.s(10, weight: T.w500, color: AppColors.toast, height: 16)),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('TEMPAT PULANGMU', style: T.s(10, color: Colors.white.withValues(alpha: .75), spacing: 1.6, height: 20)),
                const SizedBox(height: 4),
                Text(kos.nama, style: T.s(29, weight: T.w600, color: Colors.white, height: 32, spacing: -.9)),
                const SizedBox(height: 4),
                Text(kos.locationLabel, style: T.s(12, color: Colors.white.withValues(alpha: .85), height: 20)),
              ]),
            ),
          ]),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
        child: Row(children: [
          _stat(Text(kamar.nomor, style: T.s(28, weight: T.w500, height: 40, spacing: -1)), 'Nomor kamar'),
          _stat(
            Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(kos.luasKamar?.toString() ?? '–', style: T.s(28, weight: T.w500, height: 40, spacing: -1)),
              const SizedBox(width: 4),
              Text('m²', style: T.s(11, color: AppColors.subtle2)),
            ]),
            'Luas kamar',
          ),
          _stat(Text(kamar.tipe, style: T.s(19, weight: T.w500, height: 40, spacing: -.5)), 'Tipe kamar'),
        ]),
      ),
      const SizedBox(height: 20),
      Material(
        color: AppColors.muted,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const BarangListPage())),
          child: Container(
            constraints: const BoxConstraints(minHeight: 86),
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              const IconTile(icon: 'box', size: 44, radius: 15, iconSize: 20, color: AppColors.secondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Barang Saya', style: T.s(15, weight: T.w600, height: 24)),
                  Text('${detail.itemCount} barang (${detail.unitCount} unit)', style: T.s(11, color: AppColors.inkMuted, height: 20)),
                ]),
              ),
              Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle2)),
            ]),
          ),
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('Nyaman, sudah di tempatnya.'),
          const SizedBox(height: 8),
          Text('Ringkasan kamar yang sedang kamu tempati.', style: T.body()),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(23)),
            child: Column(children: [
              _row('Sewa kamar', Text.rich(TextSpan(children: [
                TextSpan(text: Fmt.rupiah(kamar.harga), style: T.s(19, weight: T.w600, height: 24, spacing: -.5)),
                TextSpan(text: ' / bulan', style: T.s(11, color: AppColors.subtle)),
              ]))),
              const Divider(color: AppColors.border2),
              _row('Nama penghuni', Text(p.nama, textAlign: TextAlign.right, style: T.s(13, height: 24))),
              const Divider(color: AppColors.border2),
              _row('Mulai tinggal', Text(Fmt.date(p.tanggalMasuk), style: T.s(13, height: 24))),
            ]),
          ),
        ]),
      ),
      Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const SectionTitle('Yang ada di kamarmu'),
          const SizedBox(height: 16),
          if (kamar.fasilitas.isEmpty)
            Text('Belum ada fasilitas tercatat.', style: T.body())
          else
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in kamar.fasilitas)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(16)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AppIcon(AppIcon.forFacility(f), size: 16, color: AppColors.secondary),
                    const SizedBox(width: 8),
                    Text(f, style: T.s(12, color: AppColors.secondary, height: 20)),
                  ]),
                ),
            ]),
          const SizedBox(height: 12),
          Text('Fasilitas mengikuti kamar ${kamar.nomor}, sehingga bisa berbeda dari kamar lain di kos yang sama.',
              style: T.s(11, color: AppColors.subtle2, height: 24)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SectionTitle('Dekat kalau dibutuhkan'),
          const SizedBox(height: 12),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 4), child: AppIcon('pin', size: 16, color: AppColors.inkMuted)),
            const SizedBox(width: 8),
            Expanded(child: Text(kos.alamat, style: T.body())),
          ]),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Row(children: [
              InitialsAvatar(name: detail.ownerNama, size: 44, background: Colors.white, fontSize: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(detail.ownerNama, style: T.s(14, weight: T.w600, height: 24)),
                  Text('Pengelola ${kos.nama}', style: T.s(11, color: AppColors.subtle, height: 20)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          PillButton(
            label: 'Hubungi pengelola',
            icon: 'chat',
            expand: true,
            onPressed: () => showContactSheet(context, kos: kos, ownerNama: detail.ownerNama, room: kamar, residentName: p.nama),
          ),
          const SizedBox(height: 12),
          PillButton(
            label: 'Lihat detail kos',
            variant: PillVariant.secondary,
            expand: true,
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailKosPage(kosId: kos.id))),
          ),
        ]),
      ),
      Text('Role akunmu tetap pencari kos. Akses ini berasal dari data penghuni aktif yang dihubungkan pemilik.',
          textAlign: TextAlign.center, style: T.s(10, color: AppColors.faint, height: 20)),
    ]);
  }

  Widget _stat(Widget value, String label) => Expanded(
        child: Column(children: [
          SizedBox(height: 40, child: Center(child: value)),
          Text(label, style: T.s(11, color: AppColors.inkMuted, height: 20)),
        ]),
      );

  Widget _row(String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          Text(label, style: T.s(12, color: AppColors.inkMuted, height: 24)),
          const SizedBox(width: 12),
          Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
        ]),
      );
}
