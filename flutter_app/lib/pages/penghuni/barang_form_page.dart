import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/barang_dao.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/barang.dart';
import '../../utils/clock.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/form_guard.dart';
import '../../widgets/sheet.dart';

/// Form Barang (BRG-1, BRG-5): nama, kategori, jumlah, kondisi, tanggal beli.
class BarangFormPage extends StatelessWidget {
  const BarangFormPage({super.key, this.barangId});
  final int? barangId;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    final g = gutter(context);
    final editing = barangId != null;
    if (user == null) return const SizedBox.shrink();
    return DataLoader<(TenancyDetail?, Barang?)>(
      deps: [barangId, user.id],
      load: () async {
        final db = AppDatabase.instance;
        final t = await db.penghuni.tenancyDetail(user.id);
        final b = (t != null && barangId != null) ? await db.barang.get(user.id, barangId!) : null;
        return (t, b);
      },
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => _Shell(
        title: editing ? 'Ubah Barang' : 'Tambah Barang',
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: g),
          child: EmptyState(
            icon: 'box',
            title: 'Barang tidak ditemukan.',
            message: error.message,
            action: PillButton(label: 'Kembali ke daftar', onPressed: () => Navigator.of(context).maybePop()),
          ),
        ),
      ),
      builder: (context, data) {
        if (data.$1 == null) {
          return _Shell(
            title: editing ? 'Ubah Barang' : 'Tambah Barang',
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: g),
              child: EmptyState(
                icon: 'box',
                title: 'Hubungkan akunmu dulu.',
                message: 'Form barang hanya tersedia untuk akun penghuni aktif.',
                action: PillButton(label: 'Lihat Kos Saya', onPressed: () => AppScope.read(context).goTab(2)),
              ),
            ),
          );
        }
        return _BarangForm(userId: user.id, tenancy: data.$1!, barang: data.$2);
      },
    );
  }
}

class _Shell extends StatelessWidget {
  const _Shell({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: ListView(children: [
            PageHeader(title: title, subtitle: 'Barang kecil, catatan lebih rapi.', onBack: () => Navigator.of(context).maybePop()),
            child,
          ]),
        ),
      );
}

class _BarangForm extends StatefulWidget {
  const _BarangForm({required this.userId, required this.tenancy, required this.barang});
  final int userId;
  final TenancyDetail tenancy;
  final Barang? barang;
  @override
  State<_BarangForm> createState() => _BarangFormState();
}

class _BarangFormState extends State<_BarangForm> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.barang?.nama ?? '');
  late final _qty = TextEditingController(text: '${widget.barang?.jumlah ?? 1}');
  late String? _category = widget.barang?.kategori;
  late String _condition = widget.barang?.kondisi ?? 'Baik';
  late String? _date = widget.barang?.tanggalBeli;
  bool _submitted = false;
  bool _saving = false;

  bool get _editing => widget.barang != null;

  /// Isi form saat dibuka, untuk mengenali perubahan yang belum disimpan.
  late final String _initial;
  String _snapshot() => [_name.text, _qty.text, _category, _condition, _date].join('\n');

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
  }

  @override
  void dispose() {
    _name.dispose();
    _qty.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (!validateForm(_form)) return;
    setState(() => _saving = true);
    final input = BarangInput(
      nama: _name.text,
      kategori: _category!,
      jumlah: int.parse(_qty.text.trim()),
      kondisi: _condition,
      tanggalBeli: _date!,
    );
    final db = AppDatabase.instance;
    final ok = await runAction(context, () async {
      if (_editing) {
        await db.barang.update(widget.userId, widget.barang!.id, input);
      } else {
        await db.barang.create(widget.userId, input);
      }
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(_editing ? 'Perubahan barang disimpan.' : 'Barang ditambahkan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final t = widget.tenancy;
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
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              PageHeader(
                title: _editing ? 'Ubah Barang' : 'Tambah Barang',
                subtitle: 'Barang kecil, catatan lebih rapi.',
                backLabel: 'Kembali ke daftar barang',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      const AppIcon('box', size: 20, color: AppColors.inkMuted),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${t.kos.nama} · Kamar ${t.kamar.nomor}', style: T.s(12, color: AppColors.inkMuted, height: 20))),
                    ]),
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _name,
                    label: 'Nama barang',
                    hint: 'Contoh: Lampu meja',
                    maxLength: 80,
                    validator: (v) => V.requiredText(v, 'Nama barang', max: 80),
                  ),
                  const SizedBox(height: 20),
                  SelectField<String>(
                    label: 'Kategori',
                    value: _category,
                    hint: 'Pilih kategori',
                    options: [for (final c in Ref.itemCategories) SelectOption(c, c)],
                    validator: (v) => v == null ? 'Pilih kategori barang.' : null,
                    onChanged: (v) => setState(() => _category = v),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _qty,
                    label: 'Jumlah unit',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 6,
                    helper: 'Isi angka bulat, minimal 1 unit.',
                    validator: V.quantity,
                  ),
                  const SizedBox(height: 20),
                  const FieldLabel('Kondisi'),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (final c in Ref.itemConditions) ...[
                      if (c != Ref.itemConditions.first) const SizedBox(width: 12),
                      Expanded(
                        child: ChoicePill(label: c, selected: _condition == c, minHeight: 48, fontSize: 13, onTap: () => setState(() => _condition = c)),
                      ),
                    ],
                  ]),
                  const SizedBox(height: 20),
                  DateField(
                    label: 'Tanggal beli',
                    value: _date,
                    last: Clock.today(),
                    helper: 'Tanggal hari ini atau sebelumnya.',
                    validator: (v) => V.pastOrToday(v, label: 'Tanggal beli'),
                    onChanged: (v) => setState(() => _date = v),
                  ),
                  const SizedBox(height: 16),
                  Text('Catatan ini terhubung ke barang pribadimu di kamar ${t.kamar.nomor}.',
                      style: T.s(11, color: AppColors.subtle2, height: 24)),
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
            label: _editing ? 'Simpan Perubahan' : 'Simpan Barang',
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
