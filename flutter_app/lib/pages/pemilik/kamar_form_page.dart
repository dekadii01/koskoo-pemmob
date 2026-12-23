import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/kamar_dao.dart';
import '../../models/kamar.dart';
import '../../models/biaya_sewa.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/form_guard.dart';
import '../../widgets/sheet.dart';
import 'kos_form_page.dart';

/// Form Kamar (KMR-1..3): kos (terkunci saat ubah), nomor unik, tipe, harga
/// Rupiah, fasilitas; status dihitung otomatis.
class KamarFormPage extends StatelessWidget {
  const KamarFormPage({super.key, this.kosId, this.kamarId});
  final int? kosId;
  final int? kamarId;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final editing = kamarId != null;
    return DataLoader<(List<OwnedKos>, Kamar?)>(
      deps: [user.id, kosId, kamarId],
      load: () async {
        final db = AppDatabase.instance;
        final kos = await db.kos.listOwned(user.id);
        final room = editing ? await db.kamar.getOwned(user.id, kamarId!) : null;
        return (kos, room);
      },
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => _unavailable(context, editing, 'Kamar tidak tersedia.', error.message, null),
      builder: (context, data) {
        final kos = data.$1;
        if (kos.isEmpty) {
          return _unavailable(context, editing, 'Tambahkan kosmu dulu.', 'Kamar perlu terhubung ke kos yang kamu kelola.',
              PillButton(
                label: 'Tambah Kos',
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const KosFormPage())),
              ));
        }
        if (kosId != null && !kos.any((k) => k.kos.id == kosId)) {
          return _unavailable(context, editing, 'Kamar tidak tersedia.', 'Pilih kamar dari kos milikmu untuk mengubah informasinya.', null);
        }
        return _KamarForm(userId: user.id, kosList: kos, initialKos: data.$2?.kosId ?? kosId, room: data.$2);
      },
    );
  }

  Widget _unavailable(BuildContext context, bool editing, String title, String message, Widget? action) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: ListView(children: [
            PageHeader(title: editing ? 'Ubah Kamar' : 'Tambah Kamar', onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter(context)),
              child: EmptyState(
                icon: 'bed',
                title: title,
                message: message,
                action: action ?? PillButton(label: 'Kembali ke daftar', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ]),
        ),
      );
}

class _KamarForm extends StatefulWidget {
  const _KamarForm({required this.userId, required this.kosList, required this.initialKos, required this.room});
  final int userId;
  final List<OwnedKos> kosList;
  final int? initialKos;
  final Kamar? room;
  @override
  State<_KamarForm> createState() => _KamarFormState();
}

class _KamarFormState extends State<_KamarForm> {
  final _form = GlobalKey<FormState>();
  late int? _kosId = widget.initialKos ?? (widget.kosList.length == 1 ? widget.kosList.first.kos.id : null);
  late final _nomor = TextEditingController(text: widget.room?.nomor ?? '');
  late final _tipe = TextEditingController(text: widget.room?.tipe ?? '');
  late final _harga = TextEditingController(text: widget.room?.harga.toString() ?? '');
  late final _deposit = TextEditingController(text: (widget.room?.biaya.deposit ?? 0).toString());
  late String _listrik = widget.room?.biaya.listrik ?? 'konfirmasi';
  late String _air = widget.room?.biaya.air ?? 'konfirmasi';
  late final Set<String> _facilities = {...?widget.room?.fasilitas};
  bool _saving = false;
  bool _submitted = false;
  String? _serverError;

  bool get _editing => widget.room != null;

  /// Isi form saat dibuka, untuk mengenali perubahan yang belum disimpan.
  late final String _initial;
  String _snapshot() => [_kosId, _nomor.text, _tipe.text, _harga.text, _deposit.text, _listrik, _air, ...Ref.roomFacilities.where(_facilities.contains)].join('\n');

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
  }

  @override
  void dispose() {
    _nomor.dispose();
    _tipe.dispose();
    _harga.dispose();
    _deposit.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _submitted = true;
      _serverError = null;
    });
    if (!validateForm(_form)) return;
    setState(() => _saving = true);
    final input = KamarInput(
      nomor: _nomor.text,
      tipe: _tipe.text,
      harga: int.parse(_harga.text.trim()),
      fasilitas: Ref.roomFacilities.where(_facilities.contains).toList(),
      biaya: BiayaSewa(deposit: int.parse(_deposit.text.trim()), listrik: _listrik, air: _air),
    );
    final db = AppDatabase.instance;
    String? error;
    final ok = await runAction(context, () async {
      try {
        if (_editing) {
          await db.kamar.update(widget.userId, widget.room!.id, input);
        } else {
          await db.kamar.create(widget.userId, _kosId!, input);
        }
      } catch (e) {
        if (e.toString().contains('Nomor kamar')) error = e.toString();
        rethrow;
      }
    });
    if (!mounted) return;
    setState(() {
      _saving = false;
      _serverError = error;
    });
    if (ok) {
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(_editing ? 'Perubahan kamar disimpan.' : 'Kamar baru ditambahkan.');
    } else if (error != null) {
      _form.currentState?.validate();
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final price = int.tryParse(_harga.text.trim());
    final room = widget.room;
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
                title: _editing ? 'Ubah Kamar' : 'Tambah Kamar',
                subtitle: 'Siapkan ruang untuk cerita baru.',
                backLabel: 'Kembali ke daftar kamar',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  IntroCard(
                    icon: 'bed',
                    title: _editing ? 'Rapikan informasi kamarmu.' : 'Satu kamar, awal yang baru.',
                    message: _editing ? 'Perbarui harga, tipe, dan fasilitasnya.' : 'Lengkapi detail agar mudah dikenali.',
                  ),
                  const SizedBox(height: 24),
                  SelectField<int>(
                    label: 'Kos',
                    value: _kosId,
                    hint: 'Pilih kos yang dikelola',
                    enabled: !_editing,
                    helper: _editing ? 'Kamar tetap terhubung ke kos ini untuk menjaga data penghuninya.' : null,
                    options: [for (final k in widget.kosList) SelectOption(k.kos.id, k.kos.nama)],
                    validator: (v) => v == null ? 'Pilih kos milikmu.' : null,
                    onChanged: (v) => setState(() => _kosId = v),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _nomor,
                    label: 'Nomor kamar',
                    hint: 'Contoh: A6',
                    maxLength: 20,
                    helper: 'Nomor kamar harus berbeda dalam kos yang sama.',
                    onChanged: (_) {
                      if (_serverError != null) setState(() => _serverError = null);
                    },
                    validator: (v) => (V.requiredText(v, 'Nomor kamar', max: 20) != null)
                        ? 'Isi nomor kamar, maksimal 20 karakter.'
                        : _serverError,
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _tipe,
                    label: 'Tipe kamar',
                    hint: 'Contoh: Standard, AC, atau Non-AC',
                    maxLength: 40,
                    validator: (v) => V.requiredText(v, 'Tipe kamar', max: 40) != null ? 'Isi tipe kamar, maksimal 40 karakter.' : null,
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _harga,
                    label: 'Harga sewa per bulan',
                    hint: '1200000',
                    prefixText: 'Rp',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 10,
                    onChanged: (_) => setState(() {}),
                    helperWidget: Semantics(
                      liveRegion: true,
                      child: Text(
                        price != null && price > 0 ? '${Fmt.rupiah(price)} per bulan' : 'Isi nominal Rupiah tanpa titik pemisah.',
                        style: T.s(11, color: AppColors.subtle, height: 20),
                      ),
                    ),
                    validator: (v) => V.rupiah(v, label: 'harga'),
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  AppTextField(controller: _deposit, label: 'Deposit sekali', prefixText: 'Rp',
                    keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    helper: 'Isi 0 jika tidak ada deposit. Pengembalian dicatat manual.',
                    validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 0 || n > 1000000000 ? 'Isi deposit 0 sampai Rp 1.000.000.000.' : null; }),
                  const SizedBox(height: 16),
                  for (final utility in ['Listrik', 'Air']) ...[
                    SelectField<String>(label: utility, value: utility == 'Listrik' ? _listrik : _air,
                      options: [for (final value in BiayaSewa.options) SelectOption(value, BiayaSewa.label(value))],
                      onChanged: (v) => setState(() { if (utility == 'Listrik') { _listrik = v ?? 'konfirmasi'; } else { _air = v ?? 'konfirmasi'; } })),
                    const SizedBox(height: 16),
                  ],
                  Text('Fasilitas kamar', style: T.section()),
                  const SizedBox(height: 8),
                  Text('Pilih yang tersedia di kamar ini.', style: T.s(12, color: AppColors.inkMuted, height: 24)),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final f in Ref.roomFacilities) _FacilityPill(
                      label: f,
                      selected: _facilities.contains(f),
                      onTap: () => setState(() => _facilities.contains(f) ? _facilities.remove(f) : _facilities.add(f)),
                    ),
                  ]),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(22)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: AppIcon(room?.occupied == true ? 'user' : 'house', color: AppColors.inkMuted),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(
                              room?.occupied == true
                                  ? 'Sedang ditempati'
                                  : room?.reserved == true
                                      ? 'Sudah direservasi'
                                      : 'Kamar kosong',
                              style: T.s(13, weight: T.w500, color: AppColors.inkStrong)),
                          const SizedBox(height: 4),
                          Text(
                            room?.occupied == true
                                ? 'Mengubah detail kamar tidak mengubah penghuni yang menempatinya.'
                                : room?.reserved == true
                                ? 'Kamar ditahan untuk reservasi sampai check-in. Harga dan biaya pada reservasi yang sudah ada tidak ikut berubah.'
                                : 'Status akan menjadi terisi saat kamar dihubungkan ke penghuni aktif.',
                            style: T.s(11, color: AppColors.inkMuted, height: 24),
                          ),
                        ]),
                      ),
                    ]),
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
            label: _editing ? 'Simpan Perubahan' : 'Simpan Kamar',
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

class _FacilityPill extends StatelessWidget {
  const _FacilityPill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Semantics(
      checked: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? AppColors.inkStrong : Colors.white,
        shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.inkStrong : AppColors.borderAction)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: selected ? Colors.white : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(color: selected ? Colors.white.withValues(alpha: .4) : const Color(0xFFBDBDBD)),
                  ),
                  child: selected ? const Center(child: AppIcon('check', size: 12, color: AppColors.inkStrong)) : null,
                ),
                const SizedBox(width: 8),
                Text(label, style: T.s(12, color: fg)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
