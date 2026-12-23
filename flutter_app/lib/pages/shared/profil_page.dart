import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/ulasan.dart';
import '../../models/user.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/kos_image.dart';
import '../../widgets/sheet.dart';
import '../auth/register_page.dart';
import '../pencari/detail_kos_page.dart';
import '../pencari/detail_reviews.dart';

/// Profil semua role (+ logout). Tombol demo lintas role HTML diganti sesi
/// akun sungguhan.
class ProfilPage extends StatelessWidget {
  const ProfilPage({super.key});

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
            Text('Profil', style: T.tabTitle()),
            const SizedBox(height: 4),
            Text('Ruang kecil tentang kamu.', style: T.subtitle()),
          ]),
        ),
        const SizedBox(height: 20),
        if (user == null) ..._guest(context, state) else ..._signedIn(context, user),
      ],
    );
  }

  List<Widget> _guest(BuildContext context, AppState state) => [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(28)),
          child: Column(children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: AppColors.soft2)),
              child: const Center(child: AppIcon('user', size: 32, color: AppColors.secondary)),
            ),
            const SizedBox(height: 20),
            Text('Halo, penjelajah.', textAlign: TextAlign.center, style: T.s(24, weight: T.w500, height: 32, spacing: -.7)),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260),
              child: Text(
                'Masuk untuk menyimpan favorit, menulis ulasan, dan melihat kos yang kamu tempati.',
                textAlign: TextAlign.center,
                style: T.body(),
              ),
            ),
            const SizedBox(height: 24),
            PillButton(
              label: 'Masuk ke akun',
              expand: true,
              onPressed: () => state.signOut(),
            ),
            const SizedBox(height: 12),
            PillButton(
              label: 'Buat akun baru',
              variant: PillVariant.secondary,
              expand: true,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterPage())),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        PillButton(
          label: 'Tetap jelajahi kos',
          variant: PillVariant.secondary,
          expand: true,
          onPressed: () => state.tab.value = 1,
        ),
        const SizedBox(height: 20),
        ..._accountLinks(context),
      ];

  List<Widget> _signedIn(BuildContext context, AppUser user) => [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(28)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFFE9E9E9))),
              alignment: Alignment.center,
              child: Text(Fmt.initials(user.nama), style: T.s(23, weight: T.w500, color: const Color(0xFF555555), spacing: -.7)),
            ),
            const SizedBox(height: 20),
            Text(user.nama, style: T.s(25, weight: T.w600, height: 32, spacing: -.8)),
            const SizedBox(height: 4),
            Text(user.email, style: T.s(13, color: AppColors.inkMuted, height: 24)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(color: AppColors.inkStrong, borderRadius: BorderRadius.circular(99)),
                child: Text(Role.label(user.role), style: T.s(11, weight: T.w500, color: Colors.white, height: 16)),
              ),
              SoftBadge('Akun aktif', background: Colors.transparent, color: AppColors.inkMuted, border: const Color(0xFFE1E1E1)),
              if (user.isPemilik)
                SoftBadge(
                  'Verifikasi: ${Verification.label(user.statusVerifikasi)}',
                  background: Colors.transparent,
                  color: AppColors.inkMuted,
                  border: const Color(0xFFE1E1E1),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        if (user.isPencari) _PencariSummary(user: user),
        if (user.isPemilik) OwnerStatusCard(user: user),
        if (user.isAdmin)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AppIcon('shield', size: 20, color: AppColors.inkMuted),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Akun Super Admin dibuat saat database pertama kali disiapkan dan dilindungi dari penonaktifan atau penghapusan.',
                    style: T.s(12, color: AppColors.inkMuted, height: 24)),
              ),
            ]),
          ),
        const SizedBox(height: 8),
        ..._accountLinks(context),
        PillButton(
          label: 'Keluar dari akun',
          icon: 'logout',
          variant: PillVariant.secondary,
          expand: true,
          onPressed: () => _confirmLogout(context),
        ),
        const SizedBox(height: 16),
        Text('Koswata · Versi 0.2\nData tersimpan lokal di perangkat ini.',
            textAlign: TextAlign.center, style: T.s(10, color: AppColors.faint, height: 20)),
      ];

  List<Widget> _accountLinks(BuildContext context) => [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('Seputar akun'),
            const SizedBox(height: 12),
            _linkRow('chat', 'Bantuan singkat', () => _help(context)),
            const Divider(color: AppColors.soft2),
            _linkRow('house', 'Tentang Koswata', () => _about(context)),
          ]),
        ),
      ];

  Widget _linkRow(String icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(children: [
            AppIcon(icon, size: 16, color: AppColors.inkMuted),
            const SizedBox(width: 12),
            Expanded(child: Text(label, style: T.s(13))),
            Transform.rotate(angle: -1.5708, child: const AppIcon('chevron', size: 16, color: AppColors.subtle)),
          ]),
        ),
      );

  void _help(BuildContext context) => showAppSheet<void>(
        context,
        title: 'Sedikit bantuan',
        builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (q, a) in const [
            ('Bagaimana menyimpan kos?', 'Ketuk ikon hati di kartu atau detail kos. Pilihanmu dapat dilihat dari menu Favorit.'),
            ('Ingin menanyakan kamar?', 'Buka detail kos dan pilih kamar kosong. Ketuk Ajukan Sewa untuk mengajukan, atau tanya dulu lewat WhatsApp.'),
            ('Akun belum terhubung ke kos?', 'Akun terhubung otomatis saat check-in dari pengajuan sewa. Penghuni lama dapat meminta pemilik menghubungkan akunnya. Role akun tetap pencari kos.'),
            ('Akun pemilik menunggu verifikasi?', 'Kamu tetap dapat mencatat kos. Kos tampil di pencarian setelah Super Admin menyetujui akunmu.'),
          ]) ...[
            Text(q, style: T.s(13, weight: T.w600, color: Colors.black, height: 24)),
            Text(a, style: T.s(13, color: AppColors.inkMuted, height: 24)),
            const SizedBox(height: 16),
          ],
        ]),
      );

  void _about(BuildContext context) => showAppSheet<void>(
        context,
        title: 'Tentang Koswata',
        builder: (_) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tempat pulang, awal cerita.', style: T.s(14, color: Colors.black, height: 24)),
          const SizedBox(height: 12),
          const Text('Koswata membantu pencari menemukan kos di Bali dan membantu pemilik mencatat kamar, penghuni, serta pembayaran sewa dalam satu database lokal.'),
          const SizedBox(height: 16),
          Text('Data tersimpan di perangkat ini (SQLite). Peta dan WhatsApp memerlukan koneksi internet.',
              style: T.s(12, color: AppColors.inkMuted, height: 24)),
          const SizedBox(height: 20),
          Text('Versi 0.2 · Flutter native', style: T.s(11, color: AppColors.subtle2)),
        ]),
      );

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Keluar dulu?',
      object: const SizedBox.shrink(),
      message: 'Kamu akan keluar dari akun ini. Data yang sudah disimpan tetap ada di perangkat.',
      confirmLabel: 'Ya, keluar',
    );
    if (ok && context.mounted) {
      await AppScope.read(context).signOut();
      showToast('Kamu sudah keluar dari akun.');
    }
  }
}

class _PencariData {
  const _PencariData(this.favCount, this.reviews, this.tenancy);
  final int favCount;
  final List<Ulasan> reviews;
  final TenancyDetail? tenancy;
}

class _PencariSummary extends StatelessWidget {
  const _PencariSummary({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.read(context);
    return DataLoader<_PencariData>(
      deps: [user.id],
      load: () async {
        final db = AppDatabase.instance;
        return _PencariData(
          (await db.favorit.kosIds(user.id)).length,
          await db.ulasan.mine(user.id),
          await db.penghuni.tenancyDetail(user.id),
        );
      },
      loading: const LoadingView(height: 120),
      builder: (context, data) {
        final t = data.tenancy;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: _countTile('heart', data.favCount, 'Kos favorit', () => state.tab.value = 3)),
            const SizedBox(width: 12),
            Expanded(child: _countTile('star', data.reviews.length, 'Ulasanmu', () => _myReviews(context, data.reviews))),
          ]),
          Container(
            margin: const EdgeInsets.only(top: 16),
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.borderCard))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                const Expanded(child: SectionTitle('Tempat pulangmu')),
                if (t != null) SoftBadge('Penghuni aktif', background: AppColors.placeholder, color: AppColors.secondary),
              ]),
              const SizedBox(height: 12),
              if (t == null)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Belum terhubung ke kos', style: T.s(14, weight: T.w500, height: 24)),
                    const SizedBox(height: 8),
                    Text('Sudah menjadi penghuni? Minta pemilik kos menghubungkan akunmu agar informasi tempat tinggal muncul di sini.',
                        style: T.s(12, color: AppColors.inkMuted, height: 24)),
                  ]),
                )
              else ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(23)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(width: 64, height: 76, child: KosImage(path: t.kos.fotoPath)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t.kos.nama, style: T.s(16, weight: T.w600, height: 24)),
                          Text(t.kos.locationLabel, style: T.s(12, color: AppColors.inkMuted, height: 20)),
                          const SizedBox(height: 4),
                          Text('Kamar ${t.kamar.nomor}', style: T.s(12, weight: T.w500, height: 20)),
                        ]),
                      ),
                    ]),
                    const SizedBox(height: 16),
                    const Divider(color: Color(0xFFE5E5E5)),
                    const SizedBox(height: 12),
                    InfoRow(label: 'Mulai tinggal', value: Fmt.date(t.penghuni.tanggalMasuk)),
                    const SizedBox(height: 8),
                    const InfoRow(label: 'Terhubung sebagai', value: 'Penghuni'),
                    const SizedBox(height: 16),
                    PillButton(
                      label: 'Lihat Kos Saya',
                      variant: PillVariant.secondary,
                      height: 44,
                      fontSize: 12,
                      expand: true,
                      onPressed: () => state.tab.value = 2,
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                Text('Role akunmu tetap pencari kos. Informasi penghuni muncul setelah akun dihubungkan oleh pemilik.',
                    style: T.s(11, color: AppColors.subtle, height: 20)),
              ],
            ]),
          ),
        ]);
      },
    );
  }

  Widget _countTile(String icon, int value, String label, VoidCallback onTap) => Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: AppColors.borderCard)),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              AppIcon(icon, color: AppColors.inkMuted),
              const SizedBox(width: 12),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$value', style: T.s(23, weight: T.w500, height: 28, spacing: -.8)),
                Text(label, style: T.s(11, color: AppColors.subtle, height: 20)),
              ]),
            ]),
          ),
        ),
      );

  void _myReviews(BuildContext context, List<Ulasan> reviews) => showAppSheet<void>(
        context,
        title: 'Cerita yang kamu bagikan',
        builder: (ctx) => reviews.isEmpty
            ? Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(24)),
                child: Column(children: [
                  const AppIcon('star', size: 28, color: AppColors.subtle),
                  const SizedBox(height: 12),
                  Text('Belum ada cerita', style: T.s(18, weight: T.w500, height: 24)),
                  const SizedBox(height: 8),
                  const Text('Setelah mengenal kosnya, kamu bisa berbagi pengalaman lewat halaman detail.', textAlign: TextAlign.center),
                  const SizedBox(height: 20),
                  PillButton(
                    label: 'Cari Kos',
                    height: 44,
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      AppScope.read(context).tab.value = 1;
                    },
                  ),
                ]),
              )
            : Column(children: [
                for (final r in reviews)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: AppColors.muted,
                      borderRadius: BorderRadius.circular(20),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: r.kosPublik
                            ? () {
                                Navigator.of(ctx).pop();
                                Navigator.of(context).push(MaterialPageRoute(builder: (_) => DetailKosPage(kosId: r.kosId)));
                              }
                            : null,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [
                              Expanded(child: Text(r.kosNama, style: T.s(14, weight: T.w600, color: AppColors.ink))),
                              const AppIcon('star', size: 12, filled: true, color: AppColors.ink),
                              const SizedBox(width: 4),
                              Text('${r.rating}', style: T.s(12, color: AppColors.ink)),
                            ]),
                            const SizedBox(height: 8),
                            Text(r.komentar, style: T.body()),
                            const SizedBox(height: 12),
                            if (r.kosPublik)
                              Text('Buka detail untuk mengubah ulasan', style: T.s(11, color: AppColors.subtle))
                            else ...[
                              Text('Kos ini sedang tidak tampil di pencarian.', style: T.s(11, color: AppColors.subtle)),
                              Row(children: [
                                TextLink(
                                  label: 'Ubah ulasan',
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    editReview(context, userId: r.userId, kosId: r.kosId, kosNama: r.kosNama, own: r);
                                  },
                                ),
                                const SizedBox(width: 12),
                                TextLink(
                                  label: 'Hapus ulasan',
                                  onTap: () {
                                    Navigator.of(ctx).pop();
                                    confirmDeleteReview(context, userId: r.userId, kosId: r.kosId, kosNama: r.kosNama);
                                  },
                                ),
                              ]),
                            ],
                          ]),
                        ),
                      ),
                    ),
                  ),
              ]),
      );
}

/// Status verifikasi pemilik, terpisah dari status aktif akun (AUTH-11).
class OwnerStatusCard extends StatelessWidget {
  const OwnerStatusCard({super.key, required this.user, this.compact = false});
  final AppUser user;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final status = user.statusVerifikasi;
    final (icon, title, message) = switch (status) {
      Verification.approved => (
          'shield',
          'Akun pemilik terverifikasi',
          'Kos dengan kamar kosong tampil di pencarian${user.diverifikasiPada != null ? '. Disetujui ${Fmt.date(user.diverifikasiPada)}.' : '.'}',
        ),
      Verification.rejected => (
          'bell',
          'Pengajuan pemilik ditolak',
          'Kamu tetap dapat mengelola data kos, tetapi kos belum tampil di pencarian. Hubungi admin Koswata untuk peninjauan ulang.',
        ),
      _ => (
          'bell',
          'Menunggu verifikasi admin',
          'Kamu dapat mencatat kos, kamar, penghuni, dan pembayaran sekarang. Kos tampil di pencarian setelah akun disetujui Super Admin.',
        ),
    };
    if (compact && status == Verification.approved) return const SizedBox.shrink();
    return Container(
      margin: EdgeInsets.only(bottom: compact ? 0 : 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: status == Verification.approved ? AppColors.muted : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: status == Verification.approved ? Colors.transparent : const Color(0xFFD4D4D4)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(color: AppColors.muted, shape: BoxShape.circle),
          child: Center(child: AppIcon(icon, size: 18, color: AppColors.secondary)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.s(13, weight: T.w600, height: 24)),
            const SizedBox(height: 2),
            Text(message, style: T.s(11, color: AppColors.inkMuted, height: 20)),
            if (status == Verification.rejected && (user.catatanPenolakan ?? '').isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Catatan penolakan', style: T.s(10, color: AppColors.subtle)),
                  const SizedBox(height: 2),
                  Text(user.catatanPenolakan!, style: T.s(12, height: 20)),
                ]),
              ),
            ],
          ]),
        ),
      ]),
    );
  }
}
