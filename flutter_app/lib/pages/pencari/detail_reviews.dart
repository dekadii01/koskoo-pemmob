import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/ulasan.dart';
import '../../models/user.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';
import 'detail_section.dart';

/// Bagian ulasan: rata-rata dari tabel, ulasan sendiri dapat diubah/hapus.
class ReviewsSection extends StatelessWidget {
  const ReviewsSection({super.key, required this.kos, required this.reviews, required this.average, required this.user});
  final Kos kos;
  final List<Ulasan> reviews;
  final double? average;
  final AppUser? user;

  bool get _canReview => user != null && user!.isPencari && user!.id != kos.ownerId;

  Ulasan? get _own {
    for (final r in reviews) {
      if (r.userId == user?.id) return r;
    }
    return null;
  }

  Future<void> _edit(BuildContext context) async {
    final u = user;
    if (u == null) {
      await promptLogin(context, message: 'Masuk ke akun pencari untuk menulis ulasan tentang kos ini.');
      return;
    }
    if (!_canReview) {
      showToast('Ulasan hanya dapat ditulis oleh akun pencari kos.');
      return;
    }
    await editReview(context, userId: u.id, kosId: kos.id, kosNama: kos.nama, own: _own);
  }

  Future<void> _delete(BuildContext context) async {
    final u = user;
    if (u == null) return;
    await confirmDeleteReview(context, userId: u.id, kosId: kos.id, kosNama: kos.nama);
  }

  @override
  Widget build(BuildContext context) {
    final own = _own;
    return DetailSection(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Expanded(child: SectionTitle('Kata mereka yang singgah')),
        if (_canReview)
          PillButton(
            label: own != null ? 'Ubah ulasan' : 'Tulis ulasan',
            variant: PillVariant.secondary,
            height: 36,
            fontSize: 11,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            onPressed: () => _edit(context),
          ),
      ]),
      if (reviews.isEmpty)
        Container(
          margin: const EdgeInsets.only(top: 16),
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
          child: Column(children: [
            const AppIcon('star', size: 24, color: AppColors.subtle2),
            const SizedBox(height: 8),
            Text('Belum ada ulasan', style: T.s(14, weight: T.w500)),
            const SizedBox(height: 4),
            Text('Punya pengalaman dengan kos ini? Ceritamu bisa membantu pencari berikutnya.',
                textAlign: TextAlign.center, style: T.s(12, color: AppColors.inkMuted, height: 24)),
          ]),
        )
      else ...[
        Container(
          margin: const EdgeInsets.symmetric(vertical: 16),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Text(Fmt.rating(average ?? 0), style: T.s(32, weight: T.w500, height: 40, spacing: -1)),
            const SizedBox(width: 12),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Semantics(
                label: 'Rata-rata ${Fmt.rating(average ?? 0)} dari 5 bintang',
                excludeSemantics: true,
                child: Row(children: [
                  for (var i = 0; i < 5; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: AppIcon('star',
                          size: 12,
                          filled: i < (average ?? 0).round(),
                          color: i < (average ?? 0).round() ? AppColors.ink : AppColors.starOff),
                    ),
                ]),
              ),
              const SizedBox(height: 4),
              Text('Dari ${reviews.length} ulasan', style: T.s(11, color: AppColors.inkMuted)),
            ]),
          ]),
        ),
        for (var i = 0; i < reviews.length; i++) ...[
          if (i > 0) const Divider(color: AppColors.soft2),
          _ReviewTile(
            review: reviews[i],
            mine: reviews[i].userId == user?.id,
            onEdit: () => _edit(context),
            onDelete: () => _delete(context),
          ),
        ],
      ],
      if (!_canReview) ...[
        const SizedBox(height: 12),
        if (user == null)
          Row(children: [
            Text('Masuk ke akun untuk menulis ulasan.', style: T.s(11, color: AppColors.inkMuted)),
            TextLink(label: 'Masuk', onTap: () => _edit(context), color: AppColors.inkStrong),
          ])
        else
          Text(
            user!.id == kos.ownerId ? 'Pemilik tidak dapat mengulas kosnya sendiri.' : 'Ulasan hanya dapat ditulis oleh akun pencari kos.',
            style: T.s(11, color: AppColors.inkMuted),
          ),
      ],
      const SizedBox(height: 12),
      Text('Satu akun, satu ulasan per kos. Rating dihitung dari ulasan yang tersimpan.',
          style: T.s(10, color: AppColors.faint, height: 16)),
    ]);
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review, required this.mine, required this.onEdit, required this.onDelete});
  final Ulasan review;
  final bool mine;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(color: AppColors.placeholder, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Text(review.userNama.isEmpty ? '?' : review.userNama.substring(0, 1).toUpperCase(),
                  style: T.s(12, color: AppColors.secondary)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${review.userNama.split(' ').first}${mine ? ' · Ulasanmu' : ''}', style: T.s(13, weight: T.w600, height: 20)),
                Text(Fmt.date(review.dibuatPada), style: T.s(10, color: AppColors.subtle)),
              ]),
            ),
            Semantics(
              label: '${review.rating} dari 5 bintang',
              excludeSemantics: true,
              child: Row(children: [
                const AppIcon('star', size: 12, filled: true, color: AppColors.ink),
                const SizedBox(width: 4),
                Text('${review.rating}', style: T.s(12)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Text(review.komentar, style: T.body()),
          if (mine)
            Row(children: [
              TextLink(label: 'Ubah', onTap: onEdit, color: AppColors.ink),
              const SizedBox(width: 12),
              TextLink(label: 'Hapus', onTap: onDelete, color: AppColors.inkMuted),
            ]),
        ]),
      );
}

/// Membuka form ulasan. Dipakai Detail Kos dan daftar ulasan di Profil.
Future<void> editReview(BuildContext context,
        {required int userId, required int kosId, required String kosNama, Ulasan? own}) =>
    showAppSheet<void>(
      context,
      title: own != null ? 'Perbarui ceritamu' : 'Bagaimana pengalamanmu?',
      builder: (_) => _ReviewEditor(kosId: kosId, kosNama: kosNama, own: own, userId: userId),
    );

/// Menghapus ulasan sendiri setelah konfirmasi.
Future<void> confirmDeleteReview(BuildContext context,
    {required int userId, required int kosId, required String kosNama}) async {
  final ok = await showConfirmSheet(
    context,
    title: 'Hapus ulasanmu?',
    object: SheetObjectCard(title: kosNama, subtitle: 'Ulasan dan rating milikmu'),
    message: 'Ulasan dan ratingmu akan dihapus dari kos ini. Kamu bisa menulis ulasan baru nanti.',
    confirmLabel: 'Hapus ulasan',
  );
  if (!ok || !context.mounted) return;
  await runAction(context, () async {
    await AppDatabase.instance.ulasan.deleteOwn(userId, kosId);
    if (context.mounted) AppScope.read(context).bump();
    showToast('Ulasan dihapus.');
  });
}

class _ReviewEditor extends StatefulWidget {
  const _ReviewEditor({required this.kosId, required this.kosNama, required this.own, required this.userId});
  final int kosId;
  final String kosNama;
  final Ulasan? own;
  final int userId;
  @override
  State<_ReviewEditor> createState() => _ReviewEditorState();
}

class _ReviewEditorState extends State<_ReviewEditor> {
  late int _rating = widget.own?.rating ?? 0;
  late final _comment = TextEditingController(text: widget.own?.komentar ?? '');
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  void _rate(int value) => setState(() {
        _rating = value;
        _error = null;
      });

  Future<void> _save() async {
    final error = V.rating(_rating == 0 ? null : _rating) ?? V.reviewComment(_comment.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _busy = true);
    try {
      final created = await AppDatabase.instance.ulasan.save(widget.userId, widget.kosId, _rating, _comment.text);
      if (!mounted) return;
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(created ? 'Terima kasih sudah berbagi cerita.' : 'Ulasan diperbarui.');
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Ulasan belum dapat disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text.rich(TextSpan(children: [
        const TextSpan(text: 'Ulasan untuk '),
        TextSpan(text: widget.kosNama, style: T.s(13, weight: T.w500, color: Colors.black)),
        const TextSpan(text: '. Satu akun, satu ulasan per kos.'),
      ]), style: T.s(13, color: AppColors.inkMuted, height: 24)),
      const SizedBox(height: 16),
      Text('Rating kamu', style: T.s(12, weight: T.w500, color: Colors.black)),
      const SizedBox(height: 8),
      Row(children: [
        for (var v = 1; v <= 5; v++)
          Semantics(
            button: true,
            selected: v == _rating,
            label: '$v bintang',
            excludeSemantics: true,
            onTap: () => _rate(v),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _rate(v),
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: AppIcon('star', size: 28, filled: true, color: v <= _rating ? AppColors.inkStrong : const Color(0xFFCECECE)),
                ),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 16),
      Text('Ceritakan pengalamanmu', style: T.s(12, weight: T.w500, color: Colors.black)),
      const SizedBox(height: 8),
      TextField(
        controller: _comment,
        minLines: 4,
        maxLines: 6,
        maxLength: 600,
        style: T.s(13, color: AppColors.ink, height: 24),
        decoration: fieldDecorationArea('Apa yang kamu suka atau perlu diketahui pencari lain?'),
        onChanged: (_) => setState(() => _error = null),
      ),
      if (_error != null) Semantics(liveRegion: true, child: Text(_error!, style: T.s(12, color: Colors.black, height: 20))),
      const SizedBox(height: 16),
      PillButton(
        label: widget.own != null ? 'Simpan perubahan' : 'Simpan ulasan',
        expand: true,
        loading: _busy,
        onPressed: _busy ? null : _save,
      ),
    ]);
  }
}

InputDecoration fieldDecorationArea(String hint) => InputDecoration(
      hintText: hint,
      hintStyle: T.s(13, color: AppColors.subtle2),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.all(12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppColors.borderAction)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: AppColors.borderAction)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: Colors.black, width: 1.5)),
    );
