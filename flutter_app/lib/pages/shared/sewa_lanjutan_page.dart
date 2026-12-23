import 'package:flutter/material.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../database/sewa_lanjutan_dao.dart';
import '../../models/sewa_lanjutan.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/checkout_impact.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';

class SewaLanjutanPage extends StatefulWidget {
  const SewaLanjutanPage({super.key, this.owner = false, this.kosId});
  final bool owner;
  final int? kosId;
  @override
  State<SewaLanjutanPage> createState() => _SewaLanjutanPageState();
}

class _SewaLanjutanPageState extends State<SewaLanjutanPage> {
  bool _openOnly = true;

  Future<void> _request(TenancyDetail detail, bool renewal) async {
    final sent = await showAppSheet<bool>(context,
      title: renewal ? 'Perpanjang sewa' : 'Ajukan keluar',
      builder: (_) => _RequestForm(detail: detail, renewal: renewal));
    if (sent == true && mounted) {
      AppScope.read(context).bump();
      showToast('Pengajuan terkirim ke pemilik.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    return Scaffold(body: SafeArea(
      child: DataLoader<(TenancyDetail?, List<SewaLanjutan>)>(
        deps: [user.id, widget.owner, widget.kosId],
        load: () async {
          final db = AppDatabase.instance;
          return (widget.owner ? null : await db.penghuni.tenancyDetail(user.id),
            await db.sewaLanjutan.list(user.id, owner: widget.owner, kosId: widget.kosId));
        },
        builder: (context, data) {
          final detail = data.$1;
          final rows = data.$2.where((r) => !_openOnly || r.isOpen).toList();
          final hasOpen = detail != null && data.$2.any((r) => r.penghuniId == detail.penghuni.id && r.isOpen);
          final canRenew = detail != null && (detail.penghuni.akhirSewa == null || detail.penghuni.akhirSewa!.compareTo(Clock.today()) > 0);
          return ListView(padding: const EdgeInsets.only(bottom: 32), children: [
            PageHeader(title: 'Kelanjutan Sewa', subtitle: 'Perpanjangan dan rencana keluar.',
              onBack: () => Navigator.of(context).maybePop()),
            Padding(padding: EdgeInsets.symmetric(horizontal: gutter(context)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (detail != null) ...[
                  SheetObjectCard(title: '${detail.kos.nama} · Kamar ${detail.kamar.nomor}',
                    subtitle: detail.penghuni.akhirSewa == null ? 'Sewa bulanan tanpa tanggal akhir'
                      : 'Akhir kontrak ${Fmt.date(detail.penghuni.akhirSewa)}'),
                  const SizedBox(height: 12),
                  Text('Pengajuan belum mengubah kontrak atau melepas kamar. '
                    'Perpanjangan berlaku setelah disetujui; keluar berlaku setelah check-out aktual dikonfirmasi.', style: T.body()),
                  if (hasOpen) Text('Masih ada pengajuan aktif. Selesaikan atau batalkan dahulu.', style: T.label()),
                  if (!canRenew) Text('Kontrak telah berakhir. Hubungi pemilik untuk menyelesaikan hunian dan membuat sewa baru.', style: T.body()),
                  const SizedBox(height: 12),
                  PillButton(label: 'Ajukan perpanjangan', expand: true,
                    onPressed: hasOpen || !canRenew ? null : () => _request(detail, true)),
                  const SizedBox(height: 8),
                  PillButton(label: 'Ajukan keluar', variant: PillVariant.secondary, expand: true,
                    onPressed: hasOpen ? null : () => _request(detail, false)),
                  const SizedBox(height: 24),
                ],
                if (!widget.owner && detail == null) ...[
                  Text('Tidak ada hunian aktif. Riwayat pengajuanmu tetap tersedia di bawah.', style: T.body()),
                  const SizedBox(height: 16),
                ],
                if (widget.owner) ...[
                  Text('Tinjau periode dan harga yang sudah disetujui penghuni saat mengajukan. '
                    'Setujui rencana keluar dahulu, lalu konfirmasi check-out ketika penghuni benar-benar meninggalkan kamar.', style: T.body()),
                  const SizedBox(height: 16),
                ],
                Wrap(spacing: 8, children: [
                  ChoicePill(label: 'Perlu ditindaklanjuti', selected: _openOnly, onTap: () => setState(() => _openOnly = true)),
                  ChoicePill(label: 'Semua riwayat', selected: !_openOnly, onTap: () => setState(() => _openOnly = false)),
                ]),
                const SizedBox(height: 16),
                if (rows.isEmpty) EmptyState(icon: 'house', title: 'Belum ada pengajuan di sini.',
                  message: _openOnly ? 'Pengajuan yang menunggu keputusan atau check-out akan muncul di sini.' : 'Riwayat perpanjangan dan keluar akan disimpan di sini.'),
                for (final item in rows) ...[
                  _RequestCard(key: ValueKey(item.id), item: item, owner: widget.owner),
                  const SizedBox(height: 12),
                ],
              ])),
          ]);
        },
      ),
    ));
  }
}

class _RequestForm extends StatefulWidget {
  const _RequestForm({required this.detail, required this.renewal});
  final TenancyDetail detail;
  final bool renewal;
  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  final _form = GlobalKey<FormState>();
  final _note = TextEditingController();
  int _months = 1;
  String _exit = Clock.today();
  String? _error;
  bool _saving = false;
  late final String _start = SewaLanjutan.startAfter(widget.detail.penghuni.akhirSewa);

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() { _saving = true; _error = null; });
    try {
      final userId = AppScope.read(context).user!.id;
      final dao = AppDatabase.instance.sewaLanjutan;
      if (widget.renewal) {
        await dao.requestRenewal(userId, widget.detail.penghuni.id, _months,
          expectedPrice: widget.detail.kamar.harga, expectedStart: _start, note: _note.text);
      } else {
        await dao.requestExit(userId, widget.detail.penghuni.id, _exit, note: _note.text);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Pengajuan belum dapat dikirim. Coba lagi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.detail.penghuni;
    final price = widget.detail.kamar.harga;
    final end = p.akhirSewa;
    final lastExit = end != null && end.compareTo(Clock.today()) >= 0 &&
      end.compareTo(Clock.dayOffset(Clock.today(), 365)) < 0 ? end : Clock.dayOffset(Clock.today(), 365);
    return Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetObjectCard(title: widget.detail.kos.nama, subtitle: 'Kamar ${widget.detail.kamar.nomor}'),
      const SizedBox(height: 16),
      if (widget.renewal) ...[
        SelectField<int>(label: 'Tambahan durasi', value: _months,
          options: [for (var i = 1; i <= 12; i++) SelectOption(i, '$i bulan')],
          onChanged: _saving ? (_) {} : (v) => setState(() => _months = v ?? 1)),
        const SizedBox(height: 12),
        Text('Mulai tambahan: ${Fmt.date(_start)}\nAkhir baru: ${Fmt.date(Clock.addMonths(_start, _months))} (check-out)\n'
          'Harga tambahan: ${Fmt.rupiah(price)} / bulan\nTotal tambahan: ${Fmt.rupiah(price * _months)}', style: T.label()),
        const SizedBox(height: 12),
        Text('${end == null ? 'Sewa bulananmu dijadikan kontrak dengan akhir yang jelas mulai bulan depan. ' : ''}'
          'Harga memakai harga kamar terbaru dan dikunci pada pengajuan ini. Tagihan lama tetap. '
          'Setelah disetujui pemilik, tagihan tambahan dibuat dan perpanjangan tidak bisa dibatalkan melalui tombol biasa.', style: T.body()),
      ] else ...[
        DateField(label: 'Rencana tanggal keluar', value: _exit,
          first: Clock.today(), last: lastExit,
          validator: SewaLanjutanDao.validateExitDate, onChanged: (v) => setState(() => _exit = v)),
        const SizedBox(height: 12),
        Text('Persetujuan rencana keluar belum mengosongkan kamar. Pemilik mencatat tanggal aktual saat check-out. '
          'Tagihan periode yang sudah dimulai tetap penuh; tagihan mendatang yang sudah dibayar diselesaikan langsung dengan pemilik.', style: T.body()),
      ],
      const SizedBox(height: 16),
      AppTextField(controller: _note, label: 'Catatan untuk pemilik', required: false,
        maxLines: 3, maxLength: 300, enabled: !_saving),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(_error!, style: T.label())),
      ],
      const SizedBox(height: 20),
      PillButton(label: widget.renewal ? 'Setuju rincian, kirim pengajuan' : 'Kirim pengajuan keluar',
        expand: true, loading: _saving, onPressed: _saving ? null : _submit),
    ]));
  }
}

class _RequestCard extends StatefulWidget {
  const _RequestCard({super.key, required this.item, required this.owner});
  final SewaLanjutan item;
  final bool owner;
  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  bool _busy = false;

  Future<void> _act(Future<void> Function() action, String message) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await runAction(context, action);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      AppScope.read(context).bump();
      showToast(message);
    }
  }

  Future<void> _decide(bool approve) async {
    final item = widget.item;
    final reason = await showAppSheet<String>(context,
      title: approve ? 'Setujui ${item.title.toLowerCase()}?' : 'Tolak pengajuan?',
      builder: (_) => _DecisionSheet(item: item, approve: approve));
    if (reason == null || !mounted) return;
    final actorId = AppScope.read(context).user!.id;
    await _act(() => AppDatabase.instance.sewaLanjutan.decide(actorId, item.id,
      approve: approve, reason: reason), approve ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.');
  }

  Future<void> _cancel() async {
    final item = widget.item;
    final ok = await showConfirmSheet(context, title: 'Batalkan pengajuan?',
      object: SheetObjectCard(title: item.title, subtitle: '${item.kosNama} · Kamar ${item.kamarNomor}'),
      message: 'Kontrak dan status hunian tetap. Kamu dapat mengajukan kembali setelah pembatalan.', confirmLabel: 'Batalkan pengajuan');
    if (!ok || !mounted) return;
    final actorId = AppScope.read(context).user!.id;
    await _act(() => AppDatabase.instance.sewaLanjutan.cancel(actorId, item.id), 'Pengajuan dibatalkan.');
  }

  Future<void> _cancelExit() async {
    final reason = await showAppSheet<String>(context, title: 'Batalkan rencana keluar?',
      builder: (_) => _DecisionSheet(item: widget.item, approve: false, cancelExit: true));
    if (reason == null || !mounted) return;
    final actorId = AppScope.read(context).user!.id;
    await _act(() => AppDatabase.instance.sewaLanjutan.cancelApprovedExit(actorId, widget.item.id, reason: reason),
      'Rencana keluar dibatalkan.');
  }

  Future<void> _checkout() async {
    final date = await showAppSheet<String>(context, title: 'Konfirmasi check-out aktual',
      builder: (_) => _CheckoutSheet(item: widget.item));
    if (date == null || !mounted) return;
    final actorId = AppScope.read(context).user!.id;
    await _act(() => AppDatabase.instance.sewaLanjutan.confirmCheckout(actorId, widget.item.id, date),
      'Check-out dicatat. Kamar kembali tersedia.');
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(24)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(item.title, style: T.section()),
        Text('${item.kosNama} · Kamar ${item.kamarNomor}', style: T.label()),
        if (widget.owner) Text(item.nama, style: T.body()),
        Align(alignment: Alignment.centerLeft, child: StatusBadge(label: item.statusLabel, strong: item.isOpen)),
        const SizedBox(height: 12),
        Text(item.isRenewal
          ? '${Fmt.date(item.mulai)} – ${Fmt.date(item.selesai)} (check-out)\n${item.durasi} bulan · ${Fmt.rupiah(item.harga)} / bulan\nTotal tambahan ${Fmt.rupiah(item.total)}'
          : 'Rencana keluar ${Fmt.date(item.mulai)}', style: T.body()),
        Text('Diajukan ${Fmt.date(item.dibuatPada)}', style: T.meta()),
        if (item.diputuskanPada != null) Text('Keputusan ${Fmt.date(item.diputuskanPada)}', style: T.meta()),
        if ((item.catatan ?? '').isNotEmpty) Text('Catatan: ${item.catatan}', style: T.body()),
        if ((item.alasan ?? '').isNotEmpty) Text('Catatan pemilik: ${item.alasan}', style: T.body()),
        if (item.keluarAktual != null) Text('Check-out aktual ${Fmt.date(item.keluarAktual)}', style: T.label()),
        if (!widget.owner && item.isOpen) ...[
          const SizedBox(height: 12),
          PillButton(label: 'Batalkan pengajuan', variant: PillVariant.secondary,
            onPressed: _busy ? null : _cancel),
        ],
        if (widget.owner && item.isPending) ...[
          const SizedBox(height: 12),
          PillButton(label: item.isRenewal ? 'Setujui perpanjangan' : 'Setujui rencana keluar',
            expand: true, loading: _busy, onPressed: _busy ? null : () => _decide(true)),
          const SizedBox(height: 8),
          PillButton(label: 'Tolak', variant: PillVariant.secondary,
            onPressed: _busy ? null : () => _decide(false)),
        ],
        if (widget.owner && !item.isRenewal && item.status == SewaLanjutan.disetujui) ...[
          const SizedBox(height: 12),
          Text('Pastikan penghuni benar-benar sudah meninggalkan kamar sebelum check-out.', style: T.body()),
          PillButton(label: 'Konfirmasi check-out', expand: true, loading: _busy,
            onPressed: _busy ? null : _checkout),
          const SizedBox(height: 8),
          PillButton(label: 'Batalkan rencana keluar', variant: PillVariant.secondary,
            onPressed: _busy ? null : _cancelExit),
        ],
      ]));
  }
}

class _DecisionSheet extends StatefulWidget {
  const _DecisionSheet({required this.item, required this.approve, this.cancelExit = false});
  final SewaLanjutan item;
  final bool approve;

  /// Membatalkan rencana keluar yang sudah disetujui, bukan menolak pengajuan.
  final bool cancelExit;
  @override
  State<_DecisionSheet> createState() => _DecisionSheetState();
}

class _DecisionSheetState extends State<_DecisionSheet> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  @override
  void dispose() { _reason.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final reasonLabel = widget.cancelExit ? 'Alasan pembatalan' : 'Alasan penolakan';
    return Form(key: _form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetObjectCard(title: item.nama, subtitle: '${item.kosNama} · Kamar ${item.kamarNomor}'),
      const SizedBox(height: 16),
      Text(item.isRenewal
        ? '${Fmt.date(item.mulai)} – ${Fmt.date(item.selesai)}\nHarga terkunci ${Fmt.rupiah(item.harga)}/bulan · ${item.durasi} bulan\nTotal tambahan ${Fmt.rupiah(item.total)}'
        : 'Rencana keluar ${Fmt.date(item.mulai)}', style: T.label()),
      const SizedBox(height: 12),
      Text(widget.cancelExit ? 'Hunian berlanjut seperti sebelum penghuni mengajukan keluar. Penghuni melihat alasanmu.'
        : !widget.approve ? 'Penolakan tidak mengubah kontrak atau hunian.'
        : item.isRenewal ? 'Persetujuan memperbarui akhir kontrak dan membuat tagihan tambahan. Tagihan lama tetap.'
        : 'Persetujuan hanya mencatat rencana. Kamar tetap terisi sampai check-out aktual dikonfirmasi.', style: T.body()),
      const SizedBox(height: 16),
      AppTextField(controller: _reason, label: widget.approve ? 'Catatan (opsional)' : reasonLabel,
        required: !widget.approve, maxLines: 3, maxLength: 300,
        validator: widget.approve ? null : (v) => V.requiredText(v, reasonLabel, max: 300)),
      const SizedBox(height: 20),
      PillButton(label: widget.cancelExit ? 'Batalkan rencana keluar' : widget.approve ? 'Ya, setujui' : 'Tolak pengajuan', expand: true,
        onPressed: () { if (_form.currentState?.validate() ?? false) Navigator.of(context).pop(_reason.text.trim()); }),
    ]));
  }
}

class _CheckoutSheet extends StatefulWidget {
  const _CheckoutSheet({required this.item});
  final SewaLanjutan item;
  @override
  State<_CheckoutSheet> createState() => _CheckoutSheetState();
}

class _CheckoutSheetState extends State<_CheckoutSheet> {
  final _form = GlobalKey<FormState>();
  String _date = Clock.today();
  @override
  Widget build(BuildContext context) => Form(key: _form,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SheetObjectCard(title: widget.item.nama, subtitle: '${widget.item.kosNama} · Kamar ${widget.item.kamarNomor}'),
      const SizedBox(height: 16),
      DateField(label: 'Tanggal keluar aktual', value: _date, first: widget.item.tanggalMasuk, last: Clock.today(),
        validator: (v) => V.pastOrToday(v, label: 'Tanggal keluar aktual'), onChanged: (v) => setState(() => _date = v)),
      const SizedBox(height: 12),
      CheckoutImpactView(penghuniId: widget.item.penghuniId, date: _date),
      const SizedBox(height: 12),
      Text('Catat sesuai keberangkatan sebenarnya, meskipun berbeda dari rencana. Kamar kembali tersedia dan akses hunian aktif berakhir. '
        'Riwayat tetap disimpan. Tagihan mendatang yang belum dibayar dibatalkan; periode terpakai tidak diprorata. '
        'Dana yang sudah dibayar diselesaikan langsung dengan penghuni.', style: T.body()),
      const SizedBox(height: 20),
      PillButton(label: 'Sudah keluar, konfirmasi check-out', expand: true,
        onPressed: () { if (_form.currentState?.validate() ?? false) Navigator.of(context).pop(_date); }),
    ]));
}
