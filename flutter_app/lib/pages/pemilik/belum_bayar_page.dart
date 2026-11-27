import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/penghuni.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import 'owner_common.dart';
import 'pembayaran_form_page.dart';
import 'pemilik_shell.dart';

class _UnpaidData {
  const _UnpaidData(this.kos, this.unpaid, this.activeCount);
  final List<OwnedKos> kos;
  final List<Penghuni> unpaid;
  final Map<int?, int> activeCount;
}

/// Belum Bayar (BYR-4, BYR-8): penghuni aktif tanpa catatan pembayaran bulan
/// berjalan (WITA). CTA memprefill form; bukan perhitungan sisa tagihan.
class BelumBayarPage extends StatefulWidget {
  const BelumBayarPage({super.key, this.kosId});
  final int? kosId;
  @override
  State<BelumBayarPage> createState() => _BelumBayarPageState();
}

class _BelumBayarPageState extends State<BelumBayarPage> {
  final _query = TextEditingController();
  late int? _kosId = widget.kosId;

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
    final month = Clock.currentMonth();
    return OwnerPushedScaffold(
      current: 3,
      child: DataLoader<_UnpaidData>(
        deps: [user.id],
        load: () async {
          final db = AppDatabase.instance;
          final people = await db.penghuni.listForOwner(user.id);
          final counts = <int?, int>{null: 0};
          for (final p in people.where((p) => p.isActive)) {
            counts[null] = counts[null]! + 1;
            counts[p.kosId] = (counts[p.kosId] ?? 0) + 1;
          }
          return _UnpaidData(await db.kos.listOwned(user.id), await db.pembayaran.unpaid(user.id), counts);
        },
        builder: (context, data) {
          final validScope = _kosId == null || data.kos.any((k) => k.kos.id == _kosId);
          final q = _query.text.trim().toLowerCase();
          final rows = data.unpaid
              .where((p) => (_kosId == null || p.kosId == _kosId) && (q.isEmpty || '${p.nama} ${p.kamarNomor}'.toLowerCase().contains(q)))
              .toList();
          final total = rows.fold<int>(0, (s, p) => s + p.harga);
          final active = data.activeCount[_kosId] ?? 0;
          return ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PageHeader(
                title: 'Belum Bayar',
                subtitle: 'Pantau sewa bulan berjalan.',
                backLabel: 'Kembali',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: !validScope
                    ? const KosUnavailable(message: 'Pilih kos milikmu untuk melihat catatan belum bayar.')
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        KosPicker(options: kosFilterOptions(data.kos), value: _kosId, onChanged: (v) => setState(() => _kosId = v)),
                        const SizedBox(height: 20),
                        DarkSummaryCard(
                          label: 'Sewa belum tercatat',
                          value: Fmt.rupiah(total),
                          icon: 'bell',
                          valueSize: 31,
                          footer: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(Fmt.month(month), style: T.s(12, color: Colors.white, height: 24)),
                            Text('${rows.length} penghuni aktif belum tercatat membayar${q.isNotEmpty ? ' · Sesuai pencarian' : ''}',
                                style: T.s(11, color: Colors.white.withValues(alpha: .6), height: 20)),
                          ]),
                        ),
                        const SizedBox(height: 24),
                        SearchField(controller: _query, hint: 'Cari nama atau kamar…', onChanged: (_) => setState(() {})),
                        ResultBar(
                          text: '${rows.length} penghuni${q.isNotEmpty ? ' ditemukan' : ' pada bulan ini'}',
                          onReset: q.isNotEmpty ? () => setState(_query.clear) : null,
                        ),
                        if (rows.isEmpty)
                          EmptyState(
                            icon: q.isNotEmpty ? 'search' : (active > 0 ? 'check' : 'user'),
                            title: q.isNotEmpty
                                ? 'Penghuninya belum ketemu.'
                                : active > 0
                                    ? 'Semua pembayaran tercatat.'
                                    : 'Belum ada penghuni aktif.',
                            message: q.isNotEmpty
                                ? 'Coba nama atau nomor kamar lain.'
                                : active > 0
                                    ? 'Tidak ada penghuni aktif yang belum memiliki catatan pembayaran untuk ${Fmt.month(month)}.'
                                    : 'Penghuni aktif pada kos pilihanmu akan muncul di sini jika belum tercatat membayar bulan ini.',
                            action: q.isNotEmpty
                                ? PillButton(label: 'Reset pencarian', height: 44, onPressed: () => setState(_query.clear))
                                : PillButton(
                                    label: active > 0 ? 'Lihat pembayaran' : 'Lihat penghuni',
                                    variant: PillVariant.secondary,
                                    height: 44,
                                    onPressed: () => AppScope.read(context).goTab(active > 0 ? 3 : 2),
                                  ),
                          )
                        else
                          for (final p in rows) ...[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.card,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: AppColors.border2),
                              ),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  InitialsAvatar(name: p.nama),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(p.nama, style: T.s(18, weight: T.w600, height: 28, spacing: -.4)),
                                      Text('${p.kosNama} · Kamar ${p.kamarNomor}', style: T.s(11, color: AppColors.subtle, height: 20)),
                                    ]),
                                  ),
                                ]),
                                const SizedBox(height: 16),
                                Text(Fmt.rupiah(p.harga), style: T.s(25, weight: T.w500, height: 36, spacing: -.7)),
                                Text('Sewa ${Fmt.month(month)}', style: T.s(11, color: AppColors.subtle, height: 20)),
                                const SizedBox(height: 16),
                                PillButton(
                                  label: 'Catat Pembayaran',
                                  icon: 'plus',
                                  expand: true,
                                  fontSize: 12,
                                  semanticLabel: 'Catat pembayaran ${p.nama} bulan ini',
                                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                                      builder: (_) => PembayaranFormPage(kosId: p.kosId, prefillPenghuniId: p.id))),
                                ),
                              ]),
                            ),
                            const SizedBox(height: 12),
                          ],
                        const FootNote('Berdasarkan catatan pembayaran bulan ini.\nPenghuni yang sudah keluar tidak dihitung.'),
                      ]),
              ),
            ],
          );
        },
      ),
    );
  }
}
