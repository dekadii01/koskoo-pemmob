import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../database/pengajuan_dao.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../models/pengajuan.dart';
import '../../models/sewa_lanjutan.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';

/// Memulai pengajuan sewa untuk [room] (booking lokal tanpa pembayaran).
/// Tamu diminta masuk; akun yang sudah menjadi penghuni aktif atau masih
/// punya pengajuan menunggu mendapat penjelasan, bukan form.
Future<void> startRentalRequest(BuildContext context, KosListing listing, Kamar room, {String? startDate, int months = 1}) async {
  final state = AppScope.read(context);
  final user = state.user;
  if (user == null) {
    await promptLogin(context, message: 'Masuk dengan akun pencari untuk mengajukan sewa kamar ini.');
    return;
  }
  if (!user.isPencari) {
    showToast('Pengajuan sewa tersedia untuk akun pencari kos.');
    return;
  }
  final db = AppDatabase.instance;
  try {
    final pending = (await db.pengajuan.mine(user.id)).where((p) => p.isOpen).toList();
    if (!context.mounted) return;
    if (pending.isNotEmpty) {
      final p = pending.first;
      await _info(context, p.isPending ? 'Masih menunggu' : 'Reservasimu masih aktif',
          '${p.isPending ? 'Pengajuanmu' : 'Reservasimu'} untuk ${p.kosNama} · Kamar ${p.kamarNomor} masih aktif. Batalkan dulu dari Kos Saya bila ingin mengajukan kamar lain.');
      return;
    }
    // Penghuni aktif perlu rencana keluar yang disetujui sebelum sewa baru;
    // beri tahu sebelum form diisi. Tanggalnya tetap diperiksa saat dikirim.
    final tenancy = await db.penghuni.activeTenancy(user.id);
    if (tenancy != null &&
        !(await db.sewaLanjutan.list(user.id))
            .any((s) => s.penghuniId == tenancy.id && !s.isRenewal && s.status == SewaLanjutan.disetujui)) {
      if (!context.mounted) return;
      await _info(context, 'Kamu masih menghuni kamar',
          'Akunmu terhubung ke ${tenancy.kosNama} · Kamar ${tenancy.kamarNomor}. Ajukan keluar dari Kos Saya dan tunggu persetujuan pemilik sebelum mengajukan kamar lain.');
      return;
    }
  } on DataException catch (e) {
    showToast(e.message);
    return;
  }
  if (!context.mounted) return;
  final sent = await showAppSheet<bool>(
    context,
    title: 'Ajukan sewa',
    builder: (_) => _RequestForm(listing: listing, room: room, userId: user.id, defaultName: user.nama, startDate: startDate, months: months),
  );
  if (sent == true && context.mounted) {
    state.bump();
    showToast('Pengajuan terkirim. Pantau statusnya di Kos Saya.');
  }
}

Future<void> _info(BuildContext context, String title, String message) => showAppSheet<void>(
      context,
      title: title,
      builder: (ctx) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(message, style: T.s(13, color: AppColors.inkMuted, height: 24)),
        const SizedBox(height: 20),
        PillButton(
          label: 'Lihat Kos Saya',
          expand: true,
          onPressed: () {
            Navigator.of(ctx).pop();
            AppScope.read(context).goTab(2);
          },
        ),
      ]),
    );

class _RequestForm extends StatefulWidget {
  const _RequestForm({required this.listing, required this.room, required this.userId, required this.defaultName, this.startDate, this.months = 1});
  final KosListing listing;
  final Kamar room;
  final int userId;
  final String defaultName;
  final String? startDate;
  final int months;
  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  final _form = GlobalKey<FormState>();
  late final _nama = TextEditingController(text: widget.defaultName);
  final _hp = TextEditingController();
  final _asal = TextEditingController();
  final _catatan = TextEditingController();
  late String? _date = widget.startDate ?? Clock.today();
  late int _months = widget.months;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _nama.dispose();
    _hp.dispose();
    _asal.dispose();
    _catatan.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      await AppDatabase.instance.pengajuan.create(
        widget.userId,
        widget.room.id,
        PengajuanInput(
          nama: _nama.text,
          noHp: _hp.text,
          asal: _asal.text,
          rencanaMasuk: _date!,
          durasiBulan: _months,
          catatan: _catatan.text,
          expectedMonthly: widget.room.harga,
          expectedCosts: widget.room.biaya,
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SheetObjectCard(
          icon: 'bed',
          title: '${widget.listing.kos.nama} · Kamar ${room.nomor}',
          subtitle: '${Fmt.rupiah(room.harga)} / bulan · ${room.tipe}',
        ),
        const SizedBox(height: 16),
        Text(
          'Pemilik mengonfirmasi reservasi lebih dulu. Kamu menjadi penghuni aktif setelah pemilik mencatat check-in. Harga sewa berikut dikunci saat pengajuan; pembayaran dicatat terpisah.',
          style: T.s(12, color: AppColors.inkMuted, height: 22),
        ),
        const SizedBox(height: 20),
        AppTextField(
          controller: _nama,
          label: 'Nama lengkap',
          maxLength: 80,
          validator: (v) => V.requiredText(v, 'Nama lengkap', max: 80),
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _hp,
          label: 'Nomor HP',
          hint: 'Contoh: 081234567890',
          keyboardType: TextInputType.phone,
          maxLength: 18,
          validator: (v) => V.phone(v),
        ),
        const SizedBox(height: 16),
        AppTextField(
          controller: _asal,
          label: 'Asal',
          hint: 'Contoh: Singaraja',
          maxLength: 80,
          validator: (v) => V.requiredText(v, 'Asal', max: 80),
        ),
        const SizedBox(height: 16),
        DateField(
          label: 'Rencana tanggal masuk',
          value: _date,
          first: Clock.today(),
          last: PengajuanInput.latestDate,
          helper: 'Hari ini sampai 90 hari ke depan.',
          validator: PengajuanInput.validateDate,
          onChanged: (v) => setState(() => _date = v),
        ),
        const SizedBox(height: 16),
        SelectField<int>(
          label: 'Durasi sewa', value: _months,
          options: [for (var i = 1; i <= 12; i++) SelectOption(i, '$i bulan')],
          onChanged: (v) => setState(() => _months = v ?? 1),
        ),
        const SizedBox(height: 12),
        Text('Tanggal check-out: ${Fmt.date(Clock.addMonths(_date!, _months))}\n'
          '${room.biaya.summary(room.harga, _months)} '
          'Tanggal akhir adalah batas check-out; tanggal 29–31 disesuaikan ke akhir bulan tujuan.',
          style: T.s(12, color: AppColors.inkMuted, height: 22)),
        const SizedBox(height: 16),
        AppTextField(
          controller: _catatan,
          label: 'Catatan untuk pemilik',
          required: false,
          hint: 'Mis. ingin survei dulu, jam kerja, dll.',
          maxLines: 3,
          maxLength: 300,
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(_error!, style: T.s(12, height: 20))),
        ],
        const SizedBox(height: 20),
        PillButton(label: 'Kirim pengajuan', expand: true, loading: _busy, onPressed: _busy ? null : _submit),
      ]),
    );
  }
}

/// Kartu status pengajuan untuk Kos Saya (pencari belum terhubung).
class PengajuanStatusCard extends StatelessWidget {
  const PengajuanStatusCard({super.key, required this.item, required this.onCancel});
  final Pengajuan item;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final pending = item.isOpen;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: pending ? Colors.white : AppColors.muted,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: pending ? const Color(0xFFD4D4D4) : Colors.transparent),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${item.kosNama} · Kamar ${item.kamarNomor}', style: T.s(14, weight: T.w600, height: 22)),
              const SizedBox(height: 2),
              Text('${Fmt.rupiah(item.harga)} / bulan · ${item.durasiBulan} bulan\n${Fmt.date(item.rencanaMasuk)} – ${Fmt.date(item.akhirSewa)} (check-out)',
                  style: T.s(11, color: AppColors.subtle, height: 20)),
            ]),
          ),
          const SizedBox(width: 8),
          StatusBadge(label: PengajuanStatus.label(item.status), strong: pending),
        ]),
        const SizedBox(height: 8),
        Text(
          switch (item.status) {
            PengajuanStatus.menunggu when item.startPassed =>
              'Tanggal mulai sudah lewat, jadi pengajuan ini tidak bisa diterima lagi. Batalkan untuk mengajukan tanggal baru.',
            PengajuanStatus.menunggu => 'Menunggu keputusan pemilik. Kamu bisa menghubungi pemilik lewat WhatsApp dari Detail Kos.',
            PengajuanStatus.ditolak =>
              'Ditolak${item.diputuskanPada != null ? ' pada ${Fmt.date(item.diputuskanPada)}' : ''}.${(item.alasanTolak ?? '').isNotEmpty ? ' Alasan: ${item.alasanTolak}' : ''}',
            PengajuanStatus.diterima when item.periodPassed =>
              'Periode reservasi sudah lewat tanpa check-in. Batalkan untuk mengajukan sewa baru.',
            PengajuanStatus.diterima => 'Reservasi dikonfirmasi. Hubungi pemilik untuk kedatangan; akses penghuni aktif terbuka setelah check-in.',
            PengajuanStatus.checkIn => 'Check-in sudah dicatat. Lihat informasi hunian dan tagihanmu di Kos Saya.',
            PengajuanStatus.tidakDatang => 'Pemilik mencatat calon penghuni tidak datang. Reservasi dilepas.',
            _ => 'Pengajuan dibatalkan.',
          },
          style: T.s(12, color: AppColors.inkMuted, height: 20),
        ),
        if ((item.alasanBatal ?? '').isNotEmpty) Text('Alasan: ${item.alasanBatal}', style: T.body()),
        if (pending) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerLeft, child: TextLink(label: 'Batalkan pengajuan', onTap: onCancel, color: AppColors.inkMuted)),
        ],
      ]),
    );
  }
}
