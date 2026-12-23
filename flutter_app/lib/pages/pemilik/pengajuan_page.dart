import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../models/pengajuan.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'pemilik_shell.dart';
import '../shared/cancellation_sheet.dart';

/// Pengajuan Sewa (booking lokal): pemilik meninjau pengajuan untuk kamar di
/// kos miliknya, mengonfirmasi reservasi, kemudian mencatat check-in saat tiba.
class PengajuanPage extends StatefulWidget {
  const PengajuanPage({super.key});
  @override
  State<PengajuanPage> createState() => _PengajuanPageState();
}

class _PengajuanPageState extends State<PengajuanPage> {
  String _status = PengajuanStatus.menunggu;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final g = gutter(context);
    return OwnerPushedScaffold(
      current: 2,
      child: DataLoader<List<Pengajuan>>(
        deps: [user.id],
        load: () => AppDatabase.instance.pengajuan.listForOwner(user.id),
        builder: (context, all) {
          final rows = all.where((p) => p.status == _status).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PageHeader(
                title: 'Pengajuan Sewa',
                subtitle: 'Calon penghuni yang ingin tinggal.',
                backLabel: 'Kembali',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final s in PengajuanStatus.all)
                      ChoicePill(
                        label: PengajuanStatus.label(s),
                        count: all.where((p) => p.status == s).length,
                        selected: _status == s,
                        fontSize: 11,
                        onTap: () => setState(() => _status = s),
                      ),
                  ]),
                  ResultBar(text: '${rows.length} pengajuan ${PengajuanStatus.label(_status).toLowerCase()}'),
                  if (rows.isEmpty)
                    EmptyState(
                      icon: _status == PengajuanStatus.menunggu ? 'check' : 'user',
                      title: _status == PengajuanStatus.menunggu ? 'Belum ada pengajuan baru.' : 'Belum ada catatan di sini.',
                      message: _status == PengajuanStatus.menunggu
                          ? 'Pengajuan dari pencari untuk kamar kosong di kosmu akan muncul di sini.'
                          : 'Pengajuan berstatus ${PengajuanStatus.label(_status).toLowerCase()} akan tercatat di sini.',
                    )
                  else
                    for (final p in rows) ...[_RequestCard(item: p), const SizedBox(height: 12)],
                  const FootNote('Konfirmasi reservasi menahan kamar.\nCheck-in membuat penghuni aktif dan tagihan sewa.'),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.item});
  final Pengajuan item;

  Future<void> _accept(BuildContext context) async {
    final user = AppScope.read(context).user!;
    final date = await showAppSheet<String>(context, title: 'Terima pengajuan?', builder: (_) => _AcceptSheet(item: item));
    if (date == null || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.pengajuan.accept(user.id, item.id, date);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Reservasi ${item.nama} dikonfirmasi. Lanjutkan check-in saat kedatangan.');
    });
  }

  Future<void> _checkIn(BuildContext context) async {
    final ok = await showConfirmSheet(context, title: 'Konfirmasi check-in?',
      object: SheetObjectCard(title: item.nama, subtitle: '${item.kosNama} · Kamar ${item.kamarNomor}'),
      message: '${item.nama} benar-benar sudah tiba? Hunian aktif dicatat hari ini. Tagihan mengikuti periode reservasi, termasuk bila kedatangan terlambat.',
      confirmLabel: 'Sudah tiba, check-in');
    if (!ok || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.pengajuan.checkIn(AppScope.read(context).user!.id, item.id);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Check-in dicatat dan tagihan sewa dibuat.');
    });
  }

  Future<void> _cancelReservation(BuildContext context, {bool noShow = false}) async {
    final reason = await askCancellationReason(context, noShow: noShow);
    if (reason == null || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.pengajuan.cancelByOwner(AppScope.read(context).user!.id, item.id, reason: reason, noShow: noShow);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Reservasi dibatalkan.');
    });
  }

  Future<void> _reject(BuildContext context) async {
    final user = AppScope.read(context).user!;
    final reason = await showAppSheet<String>(context, title: 'Tolak pengajuan?', builder: (_) => _RejectSheet(item: item));
    if (reason == null || !context.mounted) return;
    await runAction(context, () async {
      await AppDatabase.instance.pengajuan.reject(user.id, item.id, alasan: reason);
      if (context.mounted) AppScope.read(context).bump();
      showToast('Pengajuan ditolak.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = item;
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
              Text(p.userEmail, style: T.s(11, color: AppColors.subtle, height: 20)),
            ]),
          ),
          StatusBadge(label: PengajuanStatus.label(p.status), strong: p.isPending),
        ]),
        const SizedBox(height: 16),
        Text('${p.kosNama} · Kamar ${p.kamarNomor}', style: T.s(14, weight: T.w500, height: 22)),
        Text('${Fmt.rupiah(p.harga)} / bulan', style: T.s(11, color: AppColors.subtle, height: 20)),
        const SizedBox(height: 12),
        const Divider(color: Color(0xFFE5E5E5)),
        const SizedBox(height: 12),
        InfoRow(label: 'Mulai sewa', value: Fmt.date(p.rencanaMasuk)),
        const SizedBox(height: 10),
        InfoRow(label: 'Check-out rencana', value: Fmt.date(p.akhirSewa)),
        const SizedBox(height: 10),
        Text(p.biaya.summary(p.harga, p.durasiBulan), style: T.body()),
        const SizedBox(height: 10),
        InfoRow(label: 'Durasi / total sewa', value: '${p.durasiBulan} bulan / ${Fmt.rupiah(p.harga * p.durasiBulan)}'),
        const SizedBox(height: 10),
        InfoRow(label: 'Nomor HP', value: p.noHp),
        const SizedBox(height: 10),
        InfoRow(label: 'Asal', value: p.asal),
        const SizedBox(height: 10),
        InfoRow(label: 'Diajukan', value: Fmt.date(p.dibuatPada)),
        if (p.diputuskanPada != null) ...[
          const SizedBox(height: 10),
          InfoRow(label: 'Diputuskan', value: Fmt.date(p.diputuskanPada)),
        ],
        if ((p.catatan ?? '').isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(16)),
            child: Text('“${p.catatan}”', style: T.s(12, color: AppColors.secondary, height: 20)),
          ),
        ],
        if ((p.alasanBatal ?? '').isNotEmpty) Text('Alasan pembatalan/tidak datang: ${p.alasanBatal}', style: T.body()),
        if ((p.alasanTolak ?? '').isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Alasan penolakan: ${p.alasanTolak}', style: T.s(11, color: AppColors.inkMuted, height: 20)),
        ],
        if (p.isReserved) ...[
          const SizedBox(height: 16),
          Text(p.periodPassed
            ? 'Periode reservasi sudah lewat tanpa check-in, sehingga kamar tidak lagi ditahan. Batalkan reservasi atau catat tidak datang.'
            : 'Kamar ditahan untuk reservasi ini. Check-in tersedia mulai ${Fmt.date(p.rencanaMasuk)}. '
            'Jika tamu tidak jadi datang, batalkan reservasi untuk melepas kamar.', style: T.body()),
          const SizedBox(height: 12),
          PillButton(label: 'Konfirmasi check-in', expand: true,
            onPressed: Clock.today().compareTo(p.rencanaMasuk) < 0 ||
              (p.akhirSewa != null && Clock.today().compareTo(p.akhirSewa!) >= 0)
              ? null : () => _checkIn(context)),
          TextLink(label: 'Batalkan reservasi', onTap: () => _cancelReservation(context)),
          PillButton(label: 'Catat tidak datang', variant: PillVariant.secondary,
            onPressed: Clock.today().compareTo(p.rencanaMasuk) < 0 ? null : () => _cancelReservation(context, noShow: true)),
        ],
        if (p.isPending) ...[
          if (p.startPassed) ...[
            const SizedBox(height: 12),
            Text('Tanggal mulai sudah lewat, jadi pengajuan ini tidak bisa diterima. Tolak agar pencari dapat mengajukan tanggal baru.',
                style: T.s(11, color: AppColors.ink, height: 20)),
          ] else if (p.kamarTerisi) ...[
            const SizedBox(height: 12),
            Text('Kamar masih dihuni. Persetujuan hanya bisa dilakukan jika rencana keluar penghuni sebelumnya telah disetujui dan sesuai periode pengajuan.',
                style: T.s(11, color: AppColors.ink, height: 20)),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: PillButton(
                label: 'Tolak',
                variant: PillVariant.secondary,
                expand: true,
                height: 44,
                fontSize: 12,
                onPressed: () => _reject(context),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: PillButton(
                label: 'Terima',
                icon: 'check',
                expand: true,
                height: 44,
                fontSize: 12,
                onPressed: p.startPassed ? null : () => _accept(context),
              ),
            ),
          ]),
          const SizedBox(height: 4),
          Center(
            child: TextLink(
              label: 'Hubungi via WhatsApp',
              color: AppColors.inkMuted,
              onTap: () => openExternal(
                waUrl(p.noHp, 'Halo ${p.nama}, saya pemilik ${p.kosNama}. Terkait pengajuan sewa Kamar ${p.kamarNomor}…'),
                failMessage: 'WhatsApp tidak dapat dibuka di perangkat ini.',
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

class _AcceptSheet extends StatelessWidget {
  const _AcceptSheet({required this.item});
  final Pengajuan item;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetObjectCard(title: item.nama, subtitle: '${item.kosNama} · Kamar ${item.kamarNomor}'),
      const SizedBox(height: 16),
      Text('${Fmt.date(item.rencanaMasuk)} – ${Fmt.date(item.akhirSewa)} (check-out)\n'
        '${item.durasiBulan} bulan · ${Fmt.rupiah(item.harga)} / bulan', style: T.body()),
      const SizedBox(height: 16),
      Text('Konfirmasi menahan kamar sampai check-in atau pembatalan. '
        'Pengajuan lain dengan periode yang beririsan ditolak. Data penghuni dan tagihan baru dibuat saat check-in.', style: T.body()),
      const SizedBox(height: 20),
      PillButton(label: 'Konfirmasi reservasi', expand: true,
        onPressed: () => Navigator.of(context).pop(item.rencanaMasuk)),
    ]);
}

class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.item});
  final Pengajuan item;
  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.item;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetObjectCard(title: p.nama, subtitle: '${p.kosNama} · Kamar ${p.kamarNomor}'),
      const SizedBox(height: 16),
      Text('Pencari melihat status Ditolak beserta alasanmu di Kos Saya.', style: T.s(13, color: AppColors.inkMuted, height: 24)),
      const SizedBox(height: 16),
      const FieldLabel('Alasan (opsional)', required: false, size: 12),
      const SizedBox(height: 8),
      TextField(
        controller: _reason,
        maxLines: 3,
        maxLength: 240,
        style: T.s(13, height: 24),
        decoration: fieldDecoration(hint: 'Mis. kamar sudah dipesan langsung…'),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: PillButton(label: 'Batal', variant: PillVariant.secondary, expand: true, onPressed: () => Navigator.of(context).pop())),
        const SizedBox(width: 12),
        Expanded(child: PillButton(label: 'Ya, Tolak', expand: true, onPressed: () => Navigator.of(context).pop(_reason.text.trim()))),
      ]),
    ]);
  }
}
