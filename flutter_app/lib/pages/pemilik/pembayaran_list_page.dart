import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/pembayaran.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'belum_bayar_page.dart';
import 'kos_list_page.dart';
import 'owner_common.dart';
import 'pembayaran_form_page.dart';
import 'pemilik_shell.dart';
import '../shared/tagihan_page.dart';

class _PayData {
  const _PayData(this.kos, this.rows);
  final List<OwnedKos> kos;
  final List<Pembayaran> rows;
}

/// Daftar Pembayaran (BYR-5..7): filter kos & bulan, cari nama penghuni,
/// total mengikuti filter aktif, ubah dan hapus dengan konfirmasi.
class PembayaranListPage extends StatefulWidget {
  const PembayaranListPage({super.key, this.kosId, this.asTab = false});
  final int? kosId;
  final bool asTab;
  @override
  State<PembayaranListPage> createState() => _PembayaranListPageState();
}

class _PembayaranListPageState extends State<PembayaranListPage> {
  final _query = TextEditingController();
  late int? _kosId = widget.kosId;
  String _month = Clock.currentMonth();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _step(int offset) {
    final next = Clock.monthOffset(_month, offset);
    if (next.compareTo('2000-01') < 0 || next.compareTo('2100-12') > 0) return;
    setState(() => _month = next);
  }

  Future<void> _pickMonth() async {
    final picked = await pickMonth(context, _month, title: 'Bulan pembayaran');
    if (picked != null && mounted) setState(() => _month = picked);
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final body = DataLoader<_PayData>(
      deps: [user.id, _month],
      load: () async {
        final db = AppDatabase.instance;
        return _PayData(await db.kos.listOwned(user.id), await db.pembayaran.listForOwner(user.id, month: _month));
      },
      builder: (context, data) => _content(context, data),
    );
    return widget.asTab ? body : OwnerPushedScaffold(current: 3, child: body);
  }

  Widget _content(BuildContext context, _PayData data) {
    final g = gutter(context);
    final validScope = _kosId == null || data.kos.any((k) => k.kos.id == _kosId);
    final q = _query.text.trim().toLowerCase();
    final rows = data.rows
        .where((p) => p.bulan == _month && (_kosId == null || p.kosId == _kosId) && (q.isEmpty || p.penghuniNama.toLowerCase().contains(q)))
        .toList();
    final total = rows.fold<int>(0, (s, p) => s + p.jumlah);
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          title: 'Daftar Pembayaran',
          subtitle: 'Catatan sewa, tersimpan rapi.',
          backLabel: 'Kembali ke dashboard pemilik',
          onBack: ownerBack(context, widget.asTab),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: !validScope
              ? const KosUnavailable(message: 'Pilih kos yang kamu kelola untuk melihat catatan pembayarannya.')
              : data.kos.isEmpty
                  ? EmptyState(
                      icon: 'receipt',
                      title: 'Tambahkan kosmu dulu.',
                      message: 'Catatan pembayaran perlu terhubung ke penghuni di kos milikmu.',
                      action: PillButton(
                        label: 'Lihat daftar kos',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosListPage())),
                      ),
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      PillButton(label: 'Lihat tagihan & sisa pembayaran', expand: true, variant: PillVariant.secondary,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => TagihanPage(owner: true, kosId: _kosId)))),
                      const SizedBox(height: 16),
                      KosPicker(options: kosFilterOptions(data.kos), value: _kosId, onChanged: (v) => setState(() => _kosId = v)),
                      const SizedBox(height: 20),
                      Text('Bulan pembayaran', style: T.s(12, weight: T.w500)),
                      const SizedBox(height: 8),
                      Row(children: [
                        CircleIconButton(
                          icon: 'back',
                          iconSize: 16,
                          label: 'Bulan sebelumnya',
                          background: Colors.white,
                          border: AppColors.border,
                          onPressed: () => _step(-1),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Semantics(
                            button: true,
                            label: 'Bulan pembayaran: ${Fmt.month(_month)}',
                            excludeSemantics: true,
                            onTap: _pickMonth,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: _pickMonth,
                              child: Container(
                                constraints: const BoxConstraints(minHeight: 52),
                                padding: const EdgeInsets.symmetric(horizontal: 12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(color: AppColors.border2),
                                ),
                                child: Row(children: [
                                  Expanded(child: Text(Fmt.month(_month), textAlign: TextAlign.center, style: T.s(13))),
                                  const AppIcon('chevron', size: 14, color: AppColors.subtle),
                                ]),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        CircleIconButton(
                          icon: 'arrow',
                          iconSize: 16,
                          label: 'Bulan berikutnya',
                          background: Colors.white,
                          border: AppColors.border,
                          onPressed: () => _step(1),
                        ),
                      ]),
                      const SizedBox(height: 20),
                      DarkSummaryCard(
                        label: 'Total pembayaran',
                        value: Fmt.rupiah(total),
                        icon: 'receipt',
                        valueSize: 31,
                        footer: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(Fmt.month(_month), style: T.s(12, color: Colors.white, height: 24)),
                          Text('${rows.length} pembayaran tercatat${q.isNotEmpty ? ' · Sesuai pencarian' : ''}',
                              style: T.s(11, color: Colors.white.withValues(alpha: .6), height: 20)),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Catat Pembayaran',
                        icon: 'plus',
                        expand: true,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => PembayaranFormPage(kosId: _kosId, initialMonth: _month))),
                      ),
                      const SizedBox(height: 8),
                      PillButton(
                        label: 'Lihat yang belum bayar bulan ini',
                        icon: 'bell',
                        variant: PillVariant.tertiary,
                        expand: true,
                        height: 44,
                        fontSize: 12,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => BelumBayarPage(kosId: _kosId))),
                      ),
                      const SizedBox(height: 16),
                      SearchField(controller: _query, hint: 'Cari nama penghuni…', onChanged: (_) => setState(() {})),
                      ResultBar(
                        text: '${rows.length} pembayaran${q.isNotEmpty ? ' ditemukan' : ' pada periode ini'}',
                        onReset: q.isNotEmpty ? () => setState(_query.clear) : null,
                      ),
                      if (rows.isEmpty)
                        EmptyState(
                          icon: q.isNotEmpty ? 'search' : 'receipt',
                          title: q.isNotEmpty ? 'Pembayarannya belum ketemu.' : 'Belum ada pembayaran.',
                          message: q.isNotEmpty
                              ? 'Coba nama lain atau ubah pilihan kos dan bulan.'
                              : 'Belum ada pembayaran tercatat untuk ${Fmt.month(_month)} pada kos pilihanmu.',
                          action: q.isNotEmpty ? PillButton(label: 'Reset pencarian', height: 44, onPressed: () => setState(_query.clear)) : null,
                        )
                      else
                        for (final p in rows) ...[_PaymentCard(payment: p), const SizedBox(height: 12)],
                      const FootNote('Catatan pembayaran sewa · Tidak memproses transfer uang'),
                    ]),
        ),
      ],
    );
  }
}

class _PaymentCard extends StatelessWidget {
  const _PaymentCard({required this.payment});
  final Pembayaran payment;

  Future<void> _delete(BuildContext context) async {
    final user = AppScope.read(context).user!;
    final p = payment;
    final ok = await showConfirmSheet(
      context,
      title: 'Hapus pembayaran?',
      object: SheetObjectCard(
        title: p.penghuniNama,
        subtitle: '${p.kosNama} · ${Fmt.month(p.bulan)}',
        extra: Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(Fmt.rupiah(p.jumlah), style: T.s(27, weight: T.w500, color: AppColors.ink, spacing: -.7)),
        ),
      ),
      message:
          'Catatan ini akan dihapus dan total pembayaran diperbarui. Jika catatan ini untuk bulan berjalan, penghuni aktif akan kembali masuk daftar belum bayar bulan ini. Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Hapus Pembayaran',
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.pembayaran.delete(user.id, p.id);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Pembayaran dihapus.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = payment;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.border2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InitialsAvatar(name: p.penghuniNama),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(p.penghuniNama, style: T.s(18, weight: T.w600, height: 28, spacing: -.4)),
              Text('${p.kosNama} · Kamar ${p.nomorKamarSnapshot}', style: T.s(11, color: AppColors.subtle, height: 20)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        Text(Fmt.rupiah(p.jumlah), style: T.s(25, weight: T.w500, height: 36, spacing: -.7)),
        Text('Pembayaran sewa bulanan', style: T.s(11, color: AppColors.subtle, height: 20)),
        const SizedBox(height: 16),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 16),
        InfoRow(label: 'Periode sewa', value: Fmt.month(p.bulan)),
        const SizedBox(height: 12),
        InfoRow(label: 'Tanggal bayar', value: Fmt.date(p.tanggalBayar)),
        if (p.penghuniKeluar) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(15)),
            child: Text('Riwayat pembayaran penghuni yang sudah keluar.', style: T.s(10, color: AppColors.inkMuted, height: 20)),
          ),
        ],
        const SizedBox(height: 16),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: PillButton(
              label: 'Ubah',
              icon: 'pencil',
              variant: PillVariant.secondary,
              height: 44,
              fontSize: 12,
              expand: true,
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => PembayaranFormPage(pembayaranId: p.id))),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: PillButton(label: 'Hapus', height: 44, fontSize: 12, expand: true, onPressed: () => _delete(context))),
        ]),
      ]),
    );
  }
}
