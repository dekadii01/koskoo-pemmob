import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/kos.dart';
import '../../models/penghuni.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/checkout_impact.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'kos_list_page.dart';
import 'owner_common.dart';
import 'pemilik_shell.dart';
import 'penghuni_form_page.dart';
import 'pengajuan_page.dart';
import '../shared/sewa_lanjutan_page.dart';

class _PenghuniData {
  const _PenghuniData(this.kos, this.people);
  final List<OwnedKos> kos;
  final List<Penghuni> people;
}

/// Daftar Penghuni (PNG-1, PNG-4, PNG-6): cari nama, filter Aktif/Sudah
/// Keluar, aksi ubah, keluar, dan hapus terjaga.
class PenghuniListPage extends StatefulWidget {
  const PenghuniListPage({super.key, this.kosId, this.asTab = false});
  final int? kosId;
  final bool asTab;
  @override
  State<PenghuniListPage> createState() => _PenghuniListPageState();
}

class _PenghuniListPageState extends State<PenghuniListPage> {
  final _query = TextEditingController();
  late int? _kosId = widget.kosId;
  String _status = 'active';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final body = DataLoader<_PenghuniData>(
      deps: [user.id],
      load: () async {
        final db = AppDatabase.instance;
        return _PenghuniData(await db.kos.listOwned(user.id), await db.penghuni.listForOwner(user.id));
      },
      builder: (context, data) => _content(context, data),
    );
    return widget.asTab ? body : OwnerPushedScaffold(current: 2, child: body);
  }

  Widget _content(BuildContext context, _PenghuniData data) {
    final g = gutter(context);
    final validScope = _kosId == null || data.kos.any((k) => k.kos.id == _kosId);
    final scoped = data.people.where((p) => _kosId == null || p.kosId == _kosId).toList();
    final active = scoped.where((p) => p.isActive).length;
    final q = _query.text.trim().toLowerCase();
    final results = scoped
        .where((p) => (_status == 'active' ? p.isActive : !p.isActive) && (q.isEmpty || p.nama.toLowerCase().contains(q)))
        .toList();
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        PageHeader(
          title: 'Daftar Penghuni',
          subtitle: 'Kenali mereka yang tinggal di sini.',
          backLabel: 'Kembali ke dashboard pemilik',
          onBack: ownerBack(context, widget.asTab),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: !validScope
              ? const KosUnavailable(message: 'Pilih kos yang kamu kelola untuk melihat data penghuninya.')
              : data.kos.isEmpty
                  ? EmptyState(
                      icon: 'user',
                      title: 'Tambahkan kosmu dulu.',
                      message: 'Penghuni perlu terhubung ke kamar di kos yang kamu kelola.',
                      action: PillButton(
                        label: 'Lihat daftar kos',
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const KosListPage())),
                      ),
                    )
                  : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      KosPicker(options: kosFilterOptions(data.kos), value: _kosId, onChanged: (v) => setState(() => _kosId = v)),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(25)),
                        child: Row(children: [
                          const IconTile(icon: 'user', size: 52, radius: 18),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text.rich(TextSpan(children: [
                                TextSpan(text: Fmt.twoDigits(active), style: T.s(30, weight: T.w500, height: 36, spacing: -1)),
                                TextSpan(text: '  penghuni aktif', style: T.s(12, color: AppColors.inkMuted)),
                              ])),
                              const SizedBox(height: 4),
                              Text('${scoped.length - active} penghuni sudah keluar', style: T.s(11, color: AppColors.subtle, height: 20)),
                            ]),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      PillButton(
                        label: 'Tambah Penghuni',
                        icon: 'plus',
                        expand: true,
                        onPressed: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => PenghuniFormPage(kosId: _kosId))),
                      ),
                      const SizedBox(height: 8),
                      PillButton(
                        label: 'Lihat pengajuan sewa',
                        icon: 'bell',
                        variant: PillVariant.tertiary,
                        expand: true,
                        height: 44,
                        fontSize: 12,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PengajuanPage())),
                      ),
                      const SizedBox(height: 8),
                      PillButton(label: 'Perpanjangan & pengajuan keluar', expand: true, variant: PillVariant.secondary,
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SewaLanjutanPage(owner: true, kosId: _kosId)))),
                      const SizedBox(height: 16),
                      SearchField(controller: _query, hint: 'Cari nama penghuni…', onChanged: (_) => setState(() {})),
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        ChoicePill(label: 'Aktif', count: active, selected: _status == 'active', onTap: () => setState(() => _status = 'active')),
                        ChoicePill(
                            label: 'Sudah Keluar',
                            count: scoped.length - active,
                            selected: _status == 'past',
                            onTap: () => setState(() => _status = 'past')),
                      ]),
                      ResultBar(
                        text: '${results.length} penghuni ${_status == 'active' ? 'aktif' : 'sudah keluar'}${q.isNotEmpty ? ' ditemukan' : ''}',
                        onReset: q.isNotEmpty ? () => setState(_query.clear) : null,
                      ),
                      if (results.isEmpty)
                        EmptyState(
                          icon: q.isNotEmpty ? 'search' : 'user',
                          title: q.isNotEmpty
                              ? 'Namanya belum ketemu.'
                              : _status == 'active'
                                  ? 'Belum ada penghuni aktif.'
                                  : 'Belum ada riwayat keluar.',
                          message: q.isNotEmpty
                              ? 'Coba nama lain atau periksa pilihan kos dan status penghuni.'
                              : _status == 'active'
                                  ? 'Penghuni yang menempati kamar di kos ini akan muncul di sini.'
                                  : 'Penghuni yang sudah keluar tetap tercatat di sini.',
                          action: q.isNotEmpty ? PillButton(label: 'Reset pencarian', height: 44, onPressed: () => setState(_query.clear)) : null,
                        )
                      else
                        for (final p in results) ...[_PenghuniCard(person: p), const SizedBox(height: 12)],
                      const FootNote('Riwayat penghuni, pembayaran, dan barang tetap tersimpan setelah keluar.'),
                    ]),
        ),
      ],
    );
  }
}

class _PenghuniCard extends StatelessWidget {
  const _PenghuniCard({required this.person});
  final Penghuni person;

  @override
  Widget build(BuildContext context) {
    final p = person;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(24), border: Border.all(color: AppColors.border2)),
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
        Row(children: [
          Expanded(child: Text('Status penghuni', style: T.s(11, color: AppColors.subtle))),
          p.isActive ? const StatusBadge(label: 'Aktif', strong: true, icon: 'check') : const StatusBadge(label: 'Sudah keluar'),
        ]),
        const SizedBox(height: 12),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 16),
        InfoRow(label: 'Nomor HP', value: p.noHp),
        const SizedBox(height: 12),
        InfoRow(label: 'Tanggal masuk', value: Fmt.date(p.tanggalMasuk)),
        if (!p.isActive) ...[const SizedBox(height: 12), InfoRow(label: 'Tanggal keluar', value: Fmt.date(p.tanggalKeluar))],
        const SizedBox(height: 12),
        InfoRow(label: 'Akun terhubung', value: p.userNama == null ? 'Tidak ada' : p.userActive ? p.userNama! : '${p.userNama} (nonaktif)'),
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
                  .push(MaterialPageRoute(builder: (_) => PenghuniFormPage(kosId: p.kosId, penghuniId: p.id))),
            ),
          ),
          if (p.isActive) ...[
            const SizedBox(width: 8),
            Expanded(
              child: PillButton(
                label: 'Penghuni Keluar',
                height: 44,
                fontSize: 12,
                expand: true,
                onPressed: () => _checkout(context, p),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 4),
        Center(child: TextLink(label: 'Hapus data penghuni', onTap: () => _delete(context, p), color: AppColors.inkMuted)),
      ]),
    );
  }

  Future<void> _checkout(BuildContext context, Penghuni p) async {
    final user = AppScope.read(context).user!;
    final date = await showAppSheet<String>(context, title: 'Penghuni keluar', builder: (_) => _CheckoutSheet(person: p));
    if (date == null || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.penghuni.checkout(user.id, p.id, date);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Penghuni dipindahkan ke riwayat. Kamar kembali kosong.');
    });
  }

  Future<void> _delete(BuildContext context, Penghuni p) async {
    final user = AppScope.read(context).user!;
    final blockers = p.deleteBlockers;
    if (blockers.isNotEmpty) {
      await showAppSheet<void>(
        context,
        title: 'Tidak dapat dihapus',
        builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SheetObjectCard(title: p.nama, subtitle: '${p.kosNama} · Kamar ${p.kamarNomor}'),
          const SizedBox(height: 16),
          Text('Penghuni ini memiliki ${blockers.join(', ')}. Data yang sudah dipakai tidak dapat dihapus agar riwayat tetap utuh.'
              '${p.isActive ? ' Gunakan Penghuni Keluar untuk mengosongkan kamar.' : ''}'),
          const SizedBox(height: 20),
          PillButton(label: 'Mengerti', expand: true, onPressed: () => Navigator.of(ctx).pop()),
        ]),
      );
      return;
    }
    final bills = p.billCount == 0 ? '' : ', termasuk ${p.billCount} tagihan yang belum dibayar';
    final ok = await showConfirmSheet(
      context,
      title: 'Hapus penghuni?',
      object: SheetObjectCard(title: p.nama, subtitle: '${p.kosNama} · Kamar ${p.kamarNomor}'),
      message: p.isActive
          ? 'Data penghuni belum memiliki riwayat yang perlu disimpan. Datanya dihapus$bills, dan kamar kembali kosong. Tindakan ini tidak dapat dibatalkan.'
          : 'Data riwayat penghuni ini akan dihapus$bills. Tindakan ini tidak dapat dibatalkan.',
      confirmLabel: 'Hapus',
    );
    if (!ok || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.penghuni.delete(user.id, p.id);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Data penghuni dihapus.');
    });
  }
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({required this.person});
  final Penghuni person;
  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final _form = GlobalKey<FormState>();
  String _date = Clock.today();

  @override
  Widget build(BuildContext context) {
    final p = widget.person;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetObjectCard(title: p.nama, subtitle: '${p.kosNama} · Kamar ${p.kamarNomor}'),
        const SizedBox(height: 20),
        DateField(
          label: 'Tanggal keluar',
          value: _date,
          first: p.tanggalMasuk,
          last: Clock.today(),
          validator: (v) {
            final e = V.pastOrToday(v, label: 'Tanggal keluar');
            if (e != null) return e;
            return v!.compareTo(p.tanggalMasuk) < 0 ? 'Pilih tanggal antara tanggal masuk dan hari ini.' : null;
          },
          onChanged: (v) => setState(() => _date = v),
        ),
        const SizedBox(height: 16),
        CheckoutImpactView(penghuniId: p.id, date: _date),
        const SizedBox(height: 16),
        Text(
          'Kamar akan kembali kosong. Riwayat penghuni, pembayaran, dan barang tetap tersimpan. Akun yang terhubung tidak lagi memiliki akses penghuni aktif di kamar ini.',
          style: T.s(12, color: AppColors.inkMuted, height: 24),
        ),
        const SizedBox(height: 24),
        Row(children: [
          Expanded(child: PillButton(label: 'Batal', variant: PillVariant.secondary, expand: true, onPressed: () => Navigator.of(context).pop())),
          const SizedBox(width: 12),
          Expanded(
            child: PillButton(
              label: 'Konfirmasi Keluar',
              expand: true,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              onPressed: () {
                if (_form.currentState?.validate() ?? false) Navigator.of(context).pop(_date);
              },
            ),
          ),
        ]),
      ]),
    );
  }
}
