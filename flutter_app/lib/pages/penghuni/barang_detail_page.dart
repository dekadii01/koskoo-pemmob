import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/barang.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/sheet.dart';
import 'barang_form_page.dart';

/// Detail Barang (BRG-4): seluruh data + tombol ubah dan hapus.
class BarangDetailPage extends StatefulWidget {
  const BarangDetailPage({super.key, required this.barangId});
  final int barangId;
  @override
  State<BarangDetailPage> createState() => _BarangDetailPageState();
}

class _BarangDetailPageState extends State<BarangDetailPage> {
  /// Barang baru saja dihapus; halaman sedang menutup.
  bool _deleted = false;

  Future<void> _delete(BuildContext context, int userId, Barang b) async {
    final ok = await showConfirmSheet(
      context,
      title: 'Hapus barang?',
      object: SheetObjectCard(icon: Barang.iconFor(b.kategori), title: b.nama, subtitle: '${b.kategori} · ${b.jumlah} unit'),
      message: 'Barang akan dihapus dari catatanmu. Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Hapus Barang',
    );
    if (!ok || !context.mounted) return;
    final done = await runAction(context, () => AppDatabase.instance.barang.delete(userId, b.id));
    if (done && context.mounted) {
      _deleted = true;
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast('Barang berhasil dihapus.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final g = gutter(context);
    if (user == null) return const SizedBox.shrink();
    return DataLoader<(Barang, TenancyDetail?)>(
      deps: [widget.barangId, user.id],
      load: () async {
        final db = AppDatabase.instance;
        final b = await db.barang.get(user.id, widget.barangId);
        return (b, await db.penghuni.tenancyDetail(user.id));
      },
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => _deleted ? const Scaffold(backgroundColor: Colors.white) : Scaffold(
        body: SafeArea(
          child: Column(children: [
            PageHeader(title: 'Detail Barang', onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: EmptyState(
                icon: 'box',
                title: 'Barang tidak ditemukan.',
                message: error.message,
                action: PillButton(label: 'Kembali ke daftar', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ]),
        ),
      ),
      builder: (context, data) {
        final b = data.$1;
        final t = data.$2;
        final rusak = b.kondisi == 'Rusak';
        return Scaffold(
          backgroundColor: Colors.white,
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: EdgeInsets.fromLTRB(0, 0, 0, 32),
              children: [
                PageHeader(title: 'Detail Barang', backLabel: 'Kembali ke daftar barang', onBack: () => Navigator.of(context).maybePop()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: g),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(28)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        IconTile(icon: Barang.iconFor(b.kategori), size: 64, radius: 22, iconSize: 32, color: AppColors.secondary),
                        const SizedBox(height: 24),
                        Text(b.kategori, style: T.s(12, color: AppColors.inkMuted, height: 20)),
                        const SizedBox(height: 4),
                        Text(b.nama, style: T.s(28, weight: T.w500, height: 36, spacing: -.8)),
                        const SizedBox(height: 24),
                        IntrinsicHeight(
                          child: Row(children: [
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('Jumlah barang', style: T.s(11, color: AppColors.inkMuted)),
                                const SizedBox(height: 8),
                                Text.rich(TextSpan(children: [
                                  TextSpan(text: '${b.jumlah} ', style: T.s(30, weight: T.w500, height: 40, spacing: -1)),
                                  TextSpan(text: 'unit', style: T.s(12, color: AppColors.inkMuted)),
                                ])),
                              ]),
                            ),
                            const VerticalDivider(width: 1, color: AppColors.borderAction),
                            const SizedBox(width: 20),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('Kondisi', style: T.s(11, color: AppColors.inkMuted)),
                                const SizedBox(height: 12),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: rusak ? const Color(0xFFA9A9A9) : Colors.transparent),
                                  ),
                                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                                    if (!rusak) ...[const AppIcon('check', size: 14), const SizedBox(width: 6)],
                                    Text(b.kondisi, style: T.s(12)),
                                  ]),
                                ),
                              ]),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 28),
                    Text('Tentang barang ini', style: T.s(19, weight: T.w600, spacing: -.4)),
                    const SizedBox(height: 8),
                    _row('Tanggal beli', Text(Fmt.date(b.tanggalBeli), textAlign: TextAlign.right, style: T.s(13, height: 24))),
                    const Divider(),
                    _row(
                      'Tempat tinggal',
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(t?.kos.nama ?? '-', style: T.s(13, height: 24)),
                        Text('Kamar ${t?.kamar.nomor ?? '-'}', style: T.s(11, color: AppColors.subtle)),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: const Color(0xFFF7F7F7), borderRadius: BorderRadius.circular(20)),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const AppIcon('box', size: 20, color: AppColors.inkMuted),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text('Catatan barang pribadimu. Perbarui jika jumlah atau kondisinya berubah.',
                              style: T.s(12, color: AppColors.inkMuted, height: 24)),
                        ),
                      ]),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          bottomNavigationBar: FooterBar(children: [
            PillButton(
              label: 'Hapus',
              variant: PillVariant.secondary,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              onPressed: () => _delete(context, user.id, b),
            ),
            Expanded(
              child: PillButton(
                label: 'Ubah Barang',
                icon: 'pencil',
                expand: true,
                onPressed: () =>
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => BarangFormPage(barangId: b.id))),
              ),
            ),
          ]),
        );
      },
    );
  }

  Widget _row(String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: T.s(13, color: AppColors.inkMuted, height: 24)),
          const SizedBox(width: 20),
          Expanded(child: Align(alignment: Alignment.centerRight, child: value)),
        ]),
      );
}
