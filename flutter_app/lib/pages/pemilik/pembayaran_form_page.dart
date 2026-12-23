import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/pembayaran_dao.dart';
import '../../models/kos.dart';
import '../../models/pembayaran.dart';
import '../../models/penghuni.dart';
import '../../models/tagihan.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/form_guard.dart';
import '../../widgets/sheet.dart';

class _PayFormData {
  const _PayFormData(this.kos, this.people, this.payment, this.bills);
  final List<OwnedKos> kos;
  final List<Penghuni> people;
  final Pembayaran? payment;
  final List<Tagihan> bills;
}

/// Form Pembayaran (BYR-1..3, BYR-6..8): kos/penghuni, bulan sewa YYYY-MM,
/// nominal (default harga kamar), tanggal bayar. Penghuni yang sudah keluar
/// tetap dapat dipilih untuk koreksi riwayat.
class PembayaranFormPage extends StatelessWidget {
  const PembayaranFormPage({super.key, this.kosId, this.pembayaranId, this.prefillPenghuniId, this.initialMonth});
  final int? kosId;
  final int? pembayaranId;
  final int? prefillPenghuniId;
  final String? initialMonth;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final editing = pembayaranId != null;
    return DataLoader<_PayFormData>(
      deps: [user.id, kosId, pembayaranId, prefillPenghuniId],
      load: () async {
        final db = AppDatabase.instance;
        final payment = editing ? await db.pembayaran.getOwned(user.id, pembayaranId!) : null;
        final bills = await db.tagihan.list(user.id, owner: true);
        return _PayFormData(await db.kos.listOwned(user.id), await db.penghuni.listForOwner(user.id), payment, bills);
      },
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => _unavailable(context, editing, 'Pembayaran tidak tersedia.', error.message),
      builder: (context, data) {
        if (data.kos.isEmpty) {
          return _unavailable(context, editing, 'Tambahkan kosmu dulu.', 'Catatan pembayaran perlu terhubung ke penghuni di kos milikmu.');
        }
        if (data.people.isEmpty) {
          return _unavailable(context, editing, 'Belum ada penghuni tercatat.', 'Tambahkan penghuni terlebih dahulu sebelum mencatat pembayaran.');
        }
        return _PayForm(
          userId: user.id,
          data: data,
          initialKos: data.payment?.kosId ?? kosId,
          prefill: prefillPenghuniId,
          initialMonth: data.payment?.bulan ?? initialMonth,
        );
      },
    );
  }

  Widget _unavailable(BuildContext context, bool editing, String title, String message) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: ListView(children: [
            PageHeader(title: editing ? 'Ubah Pembayaran' : 'Catat Pembayaran', onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter(context)),
              child: EmptyState(
                icon: 'receipt',
                title: title,
                message: message,
                action: PillButton(label: 'Kembali', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ]),
        ),
      );
}

class _PayForm extends StatefulWidget {
  const _PayForm({required this.userId, required this.data, required this.initialKos, required this.prefill, required this.initialMonth});
  final int userId;
  final _PayFormData data;
  final int? initialKos;
  final int? prefill;
  final String? initialMonth;
  @override
  State<_PayForm> createState() => _PayFormState();
}

class _PayFormState extends State<_PayForm> {
  final _form = GlobalKey<FormState>();
  Pembayaran? get _payment => widget.data.payment;
  bool get _editing => _payment != null;

  late int? _kosId = widget.initialKos ?? (widget.data.kos.length == 1 ? widget.data.kos.first.kos.id : null);
  late int? _penghuniId = _payment?.penghuniId ?? widget.prefill ?? _defaultResident(_kosId);
  late String? _month = _monthFor(_penghuniId, widget.initialMonth);
  late String? _date = _payment?.tanggalBayar ?? Clock.today();
  late final _amount = TextEditingController(text: _payment?.jumlah.toString() ?? _priceOf(_penghuniId)?.toString() ?? '');
  String? _dupError;
  bool _saving = false;
  bool _submitted = false;

  /// Isi form saat dibuka, untuk mengenali perubahan yang belum disimpan.
  late final String _initial;
  String _snapshot() => [_kosId, _penghuniId, _month, _date, _amount.text].join('\n');

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
    _checkDuplicate();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  List<Penghuni> _peopleOf(int? kosId) {
    final list = widget.data.people.where((p) => p.kosId == kosId).toList()
      ..sort((a, b) {
        final byActive = (a.isActive ? 0 : 1).compareTo(b.isActive ? 0 : 1);
        return byActive != 0 ? byActive : a.nama.toLowerCase().compareTo(b.nama.toLowerCase());
      });
    return list;
  }

  int? _defaultResident(int? kosId) {
    final active = _peopleOf(kosId).where((p) => p.isActive).toList();
    return active.length == 1 ? active.first.id : null;
  }

  int? _priceOf(int? penghuniId) {
    for (final bill in widget.data.bills) {
      if (bill.penghuniId == penghuniId && bill.bulan == _month) return bill.jumlah;
    }
    return null;
  }

  /// Periode yang masih bisa dicatat: [preferred] bila termasuk, selain itu
  /// yang paling lama belum dibayar. Null bila semuanya sudah tercatat.
  String? _monthFor(int? penghuniId, String? preferred) {
    final open = widget.data.bills
        .where((b) => b.penghuniId == penghuniId && (b.pembayaranId == null ? b.sisa > 0 : b.pembayaranId == _payment?.id))
        .toList()
      ..sort((a, b) => a.mulai.compareTo(b.mulai));
    if (open.any((b) => b.bulan == preferred)) return preferred;
    return open.isEmpty ? null : open.first.bulan;
  }

  Future<void> _checkDuplicate() async {
    final id = _penghuniId;
    final requestedMonth = _month;
    if (id == null || requestedMonth == null) {
      if (_dupError != null) setState(() => _dupError = null);
      return;
    }
    final exists = await AppDatabase.instance.pembayaran.exists(widget.userId, id, requestedMonth, exceptId: _payment?.id);
    if (!mounted || id != _penghuniId || requestedMonth != _month) return;
    setState(() => _dupError = exists ? 'Penghuni ini sudah memiliki pembayaran untuk bulan tersebut. Ubah catatan yang sudah ada.' : null);
    if (_submitted) _form.currentState?.validate();
  }

  void _onResidentChanged(int? id) {
    setState(() {
      _penghuniId = id;
      _month = _monthFor(id, _month ?? widget.initialMonth);
      final price = _priceOf(id);
      _amount.text = price?.toString() ?? '';
    });
    _checkDuplicate();
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (!validateForm(_form)) return;
    setState(() => _saving = true);
    final input = PembayaranInput(
      penghuniId: _penghuniId!,
      bulan: _month!,
      jumlah: int.parse(_amount.text.trim()),
      tanggalBayar: _date!,
    );
    final db = AppDatabase.instance;
    final ok = await runAction(context, () async {
      if (_editing) {
        await db.pembayaran.update(widget.userId, _payment!.id, input);
      } else {
        await db.pembayaran.create(widget.userId, input);
      }
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(_editing ? 'Perubahan pembayaran disimpan.' : 'Pembayaran berhasil dicatat.');
    } else {
      _checkDuplicate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final people = _peopleOf(_kosId);
    final amount = int.tryParse(_amount.text.trim());
    return FormGuard(
      isDirty: () => _snapshot() != _initial,
      saving: _saving,
      child: Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Form(
          key: _form,
          autovalidateMode: _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              PageHeader(
                title: _editing ? 'Ubah Pembayaran' : 'Catat Pembayaran',
                subtitle: 'Satu catatan, lebih mudah dipantau.',
                backLabel: 'Kembali',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  IntroCard(
                    icon: 'receipt',
                    title: _editing ? 'Perbarui catatan sewanya.' : 'Catat yang sudah diterima.',
                    message: 'Isi total uang yang sudah diterima untuk periode ini. Jika dicicil, ubah total pada catatan yang sama. Nominal tagihan mengikuti kontrak, bukan harga kamar terbaru.',
                  ),
                  const SizedBox(height: 24),
                  SelectField<int>(
                    label: 'Kos',
                    value: _kosId,
                    hint: 'Pilih kos yang dikelola',
                    options: [for (final k in widget.data.kos) SelectOption(k.kos.id, k.kos.nama)],
                    validator: (v) => v == null ? 'Pilih kos milikmu.' : null,
                    onChanged: (v) {
                      setState(() => _kosId = v);
                      _onResidentChanged(_defaultResident(v));
                    },
                  ),
                  const SizedBox(height: 20),
                  SelectField<int>(
                    label: 'Penghuni',
                    value: _penghuniId,
                    hint: 'Pilih penghuni',
                    enabled: _kosId != null,
                    emptyMessage: 'Belum ada penghuni tercatat di kos ini.',
                    helper: _kosId == null
                        ? 'Pilih kos terlebih dahulu.'
                        : people.isEmpty
                            ? 'Belum ada penghuni tercatat di kos ini.'
                            : 'Riwayat penghuni yang sudah keluar tetap dapat dipilih untuk koreksi atau pencatatan pembayaran.',
                    options: [
                      for (final p in people)
                        SelectOption(p.id, '${p.nama} · Kamar ${p.kamarNomor}', subtitle: p.isActive ? 'Aktif' : 'Sudah keluar'),
                    ],
                    validator: (v) => v == null ? 'Pilih penghuni dari kos ini.' : null,
                    onChanged: _onResidentChanged,
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text('Rincian sewa', style: T.section()),
                  const SizedBox(height: 20),
                  SelectField<String>(
                    label: 'Periode tagihan',
                    value: _month,
                    hint: 'Pilih periode',
                    helper: _penghuniId != null && _monthFor(_penghuniId, _month) == null
                        ? 'Semua tagihan penghuni ini sudah punya catatan. Untuk cicilan, ubah catatan yang sudah ada.'
                        : null,
                    options: [for (final t in widget.data.bills.where((b) => b.penghuniId == _penghuniId))
                      SelectOption(t.bulan, '${Fmt.date(t.mulai)} – ${Fmt.date(t.selesai)}',
                        subtitle: '${Fmt.rupiah(t.jumlah)} · ${t.status}')],
                    emptyMessage: 'Belum ada tagihan untuk penghuni ini.',
                    validator: (v) => !widget.data.bills.any((b) => b.penghuniId == _penghuniId && b.bulan == v)
                        ? 'Pilih periode tagihan yang tersedia.' : _dupError,
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _month = v;
                        _amount.text = _priceOf(_penghuniId)?.toString() ?? '';
                      });
                      _checkDuplicate();
                    },
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _amount,
                    label: 'Nominal pembayaran',
                    hint: '1200000',
                    prefixText: 'Rp',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 10,
                    onChanged: (_) => setState(() {}),
                    helperWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          amount != null && amount > 0 ? Fmt.rupiah(amount) : 'Isi nominal Rupiah tanpa titik pemisah.',
                          style: T.s(12, color: AppColors.secondary, height: 20),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('Nominal awal mengikuti tagihan periode. Isi total yang sudah diterima, termasuk cicilan sebelumnya.',
                          style: T.s(11, color: AppColors.subtle, height: 22)),
                    ]),
                    validator: (v) {
                      final error = V.rupiah(v);
                      final bill = _priceOf(_penghuniId);
                      if (error != null || bill == null || int.parse(v!.trim()) <= bill) return error;
                      return 'Maksimal ${Fmt.rupiah(bill)}, sesuai tagihan periode ini.';
                    },
                  ),
                  const SizedBox(height: 20),
                  DateField(
                    label: 'Tanggal bayar',
                    value: _date,
                    last: Clock.today(),
                    validator: (v) => V.pastOrToday(v, label: 'Tanggal bayar') == null
                        ? null
                        : 'Pilih tanggal bayar yang valid, hari ini atau sebelumnya.',
                    onChanged: (v) => setState(() => _date = v),
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(21)),
                    child: Text(
                      'Catat pembayaran yang sudah diterima. Menyimpan catatan ini tidak memproses transfer uang.',
                      style: T.s(11, color: AppColors.inkMuted, height: 24),
                    ),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: FooterBar(children: [
        PillButton(label: 'Batal', variant: PillVariant.secondary, onPressed: () => Navigator.of(context).maybePop()),
        Expanded(
          child: PillButton(
            label: _editing ? 'Simpan Perubahan' : 'Simpan Pembayaran',
            expand: true,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ]),
      ),
    );
  }
}
