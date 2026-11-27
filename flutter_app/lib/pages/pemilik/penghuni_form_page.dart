import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../models/penghuni.dart';
import '../../models/user.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'kos_form_page.dart';

class _FormData {
  const _FormData(this.kos, this.rooms, this.users, this.person);
  final List<OwnedKos> kos;
  final List<Kamar> rooms;
  final List<AppUser> users;
  final Penghuni? person;
}

/// Form Penghuni (PNG-1, PNG-2, PNG-5, PNG-7..9): data pribadi, tanggal
/// masuk, kamar (hanya kosong / kamar saat ini), akun pencari opsional.
class PenghuniFormPage extends StatelessWidget {
  const PenghuniFormPage({super.key, this.kosId, this.penghuniId});
  final int? kosId;
  final int? penghuniId;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    final editing = penghuniId != null;
    return DataLoader<_FormData>(
      deps: [user.id, kosId, penghuniId],
      load: () async {
        final db = AppDatabase.instance;
        final person = editing ? await db.penghuni.getOwned(user.id, penghuniId!) : null;
        return _FormData(
          await db.kos.listOwned(user.id),
          await db.kamar.listForOwner(user.id),
          await db.users.linkableSeekers(user.id, exceptPenghuniId: penghuniId),
          person,
        );
      },
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => _unavailable(context, editing, 'Data tidak tersedia.', error.message, null),
      builder: (context, data) {
        if (data.kos.isEmpty) {
          return _unavailable(context, editing, 'Tambahkan kosmu dulu.', 'Penghuni perlu terhubung ke kamar di kos yang kamu kelola.',
              PillButton(
                label: 'Tambah Kos',
                onPressed: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const KosFormPage())),
              ));
        }
        if (kosId != null && !data.kos.any((k) => k.kos.id == kosId)) {
          return _unavailable(context, editing, 'Data tidak tersedia.', 'Pilih penghuni dari daftar kos milikmu.', null);
        }
        return _PenghuniForm(userId: user.id, data: data, initialKos: data.person?.kosId ?? kosId);
      },
    );
  }

  Widget _unavailable(BuildContext context, bool editing, String title, String message, Widget? action) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: ListView(children: [
            PageHeader(title: editing ? 'Ubah Penghuni' : 'Tambah Penghuni', onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter(context)),
              child: EmptyState(
                icon: 'user',
                title: title,
                message: message,
                action: action ?? PillButton(label: 'Kembali ke daftar', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ]),
        ),
      );
}

class _PenghuniForm extends StatefulWidget {
  const _PenghuniForm({required this.userId, required this.data, required this.initialKos});
  final int userId;
  final _FormData data;
  final int? initialKos;
  @override
  State<_PenghuniForm> createState() => _PenghuniFormState();
}

class _PenghuniFormState extends State<_PenghuniForm> {
  final _form = GlobalKey<FormState>();
  Penghuni? get _person => widget.data.person;
  bool get _editing => _person != null;
  bool get _past => _person != null && !_person!.isActive;

  late final _nama = TextEditingController(text: _person?.nama ?? '');
  late final _hp = TextEditingController(text: _person?.noHp ?? '');
  late final _asal = TextEditingController(text: _person?.asal ?? '');
  late String? _masuk = _person?.tanggalMasuk ?? Clock.today();
  late int? _kosId = widget.initialKos ?? (widget.data.kos.length == 1 ? widget.data.kos.first.kos.id : null);
  late int? _kamarId = _person?.kamarId;
  late int? _linkUser = _person?.userId;
  bool _saving = false;
  bool _submitted = false;

  @override
  void dispose() {
    _nama.dispose();
    _hp.dispose();
    _asal.dispose();
    super.dispose();
  }

  List<Kamar> get _roomOptions {
    if (_kosId == null) return const [];
    return widget.data.rooms
        .where((r) => r.kosId == _kosId && (_past ? r.id == _person!.kamarId : (!r.occupied || r.id == _person?.kamarId)))
        .toList();
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    final input = PenghuniInput(
      kamarId: _kamarId!,
      nama: _nama.text,
      noHp: _hp.text,
      asal: _asal.text,
      tanggalMasuk: _masuk!,
      userId: _past ? _person!.userId : _linkUser,
    );
    final db = AppDatabase.instance;
    final ok = await runAction(context, () async {
      if (_editing) {
        await db.penghuni.update(widget.userId, _person!.id, input);
      } else {
        await db.penghuni.create(widget.userId, input);
      }
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      AppScope.read(context).bump();
      Navigator.of(context).pop();
      showToast(_editing ? 'Perubahan penghuni disimpan.' : 'Penghuni baru ditambahkan.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final rooms = _roomOptions;
    final users = widget.data.users;
    String roomHint() {
      if (_past) return 'Kamar saat penghuni tinggal di kos.';
      if (_kosId == null) return 'Pilih kos terlebih dahulu.';
      if (rooms.isEmpty) return 'Belum ada kamar kosong di kos ini.';
      return _editing
          ? 'Kamar kosong dan kamar yang sedang ditempati penghuni ini tersedia untuk dipilih.'
          : 'Hanya kamar kosong yang dapat dipilih.';
    }

    return Scaffold(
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
                title: _editing ? 'Ubah Penghuni' : 'Tambah Penghuni',
                subtitle: 'Sambut cerita baru di kosmu.',
                backLabel: 'Kembali ke daftar penghuni',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  IntroCard(
                    icon: 'user',
                    title: _past
                        ? 'Riwayat tetap terjaga.'
                        : _editing
                            ? 'Kenali penghunimu lebih dekat.'
                            : 'Selamat datang di tempat baru.',
                    message: _past
                        ? 'Perbarui data pribadi tanpa mengaktifkan kembali kamar.'
                        : 'Lengkapi data dan pilih kamar yang akan ditempati.',
                  ),
                  const SizedBox(height: 24),
                  AppTextField(
                    controller: _nama,
                    label: 'Nama lengkap',
                    hint: 'Nama penghuni',
                    maxLength: 80,
                    validator: (v) => V.requiredText(v, 'Nama', max: 80) != null ? 'Isi nama lengkap, maksimal 80 karakter.' : null,
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _hp,
                    label: 'Nomor HP',
                    hint: 'Contoh: 081234567890',
                    keyboardType: TextInputType.phone,
                    maxLength: 18,
                    validator: (v) => V.phone(v),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _asal,
                    label: 'Asal',
                    hint: 'Contoh: Singaraja',
                    maxLength: 80,
                    validator: (v) => V.requiredText(v, 'Asal', max: 80) != null ? 'Isi asal penghuni, maksimal 80 karakter.' : null,
                  ),
                  const SizedBox(height: 20),
                  DateField(
                    label: 'Tanggal masuk',
                    value: _masuk,
                    last: _past ? _person!.tanggalKeluar : Clock.today(),
                    validator: (v) {
                      final e = V.pastOrToday(v, label: 'Tanggal masuk');
                      if (e != null) return e;
                      if (_past && v!.compareTo(_person!.tanggalKeluar!) > 0) {
                        return 'Tanggal masuk harus sebelum tanggal keluar.';
                      }
                      return null;
                    },
                    onChanged: (v) => setState(() => _masuk = v),
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(_past ? 'Riwayat tempat tinggal' : 'Tempat tinggalnya', style: T.section()),
                  const SizedBox(height: 20),
                  SelectField<int>(
                    label: 'Kos',
                    value: _kosId,
                    hint: 'Pilih kos yang dikelola',
                    enabled: !_editing,
                    options: [for (final k in widget.data.kos) SelectOption(k.kos.id, k.kos.nama)],
                    validator: (v) => v == null ? 'Pilih kos milikmu.' : null,
                    onChanged: (v) => setState(() {
                      _kosId = v;
                      _kamarId = null;
                    }),
                  ),
                  const SizedBox(height: 20),
                  SelectField<int>(
                    label: 'Kamar',
                    value: _kamarId,
                    hint: 'Pilih kamar',
                    enabled: !_past && _kosId != null,
                    helper: roomHint(),
                    emptyMessage: 'Belum ada kamar kosong di kos ini.',
                    options: [
                      for (final r in rooms)
                        SelectOption(
                          r.id,
                          'Kamar ${_past ? _person!.kamarNomor : r.nomor} · ${Fmt.rupiah(r.harga)}',
                          subtitle: r.id == _person?.kamarId && !_past ? 'Kamar saat ini' : r.tipe,
                        ),
                    ],
                    validator: (v) => v == null ? 'Pilih kamar kosong atau kamar yang sedang ditempati penghuni ini.' : null,
                    onChanged: (v) => setState(() => _kamarId = v),
                  ),
                  if (_past) ...[
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(18)),
                      child: Text(
                        'Sudah keluar pada ${Fmt.date(_person!.tanggalKeluar)}. Kamar dan tanggal keluar tetap tercatat sebagai riwayat.',
                        style: T.s(12, color: AppColors.inkMuted, height: 24),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text('Hubungkan akun', style: T.section()),
                  const SizedBox(height: 8),
                  Text('Opsional. Akun pencari yang terhubung bisa membuka Kos Saya dan mencatat barang pribadi.',
                      style: T.s(12, color: AppColors.inkMuted, height: 24)),
                  const SizedBox(height: 12),
                  SelectField<int?>(
                    label: 'Akun pencari',
                    required: false,
                    value: _past ? _person!.userId : _linkUser,
                    hint: 'Tanpa akun terhubung',
                    enabled: !_past,
                    helper: _past
                        ? 'Hubungan akun disimpan sebagai riwayat.'
                        : 'Satu akun hanya dapat terhubung ke satu penghuni aktif. Role akun tetap pencari kos.',
                    options: [
                      const SelectOption<int?>(null, 'Tanpa akun terhubung'),
                      if (_past && _person!.userId != null)
                        SelectOption<int?>(_person!.userId, _person!.userNama ?? 'Akun terhubung', subtitle: _person!.userEmail),
                      if (!_past)
                        for (final u in users) SelectOption<int?>(u.id, u.nama, subtitle: u.email),
                    ],
                    onChanged: (v) => setState(() => _linkUser = v),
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
            label: _editing ? 'Simpan Perubahan' : 'Simpan Penghuni',
            expand: true,
            loading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ),
      ]),
    );
  }
}
