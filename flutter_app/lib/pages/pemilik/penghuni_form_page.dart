import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../database/penghuni_dao.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../models/penghuni.dart';
import '../../utils/clock.dart';
import '../../utils/formatters.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/form_guard.dart';
import '../../widgets/sheet.dart';
import 'kos_form_page.dart';

class _FormData {
  const _FormData(this.kos, this.rooms, this.person);
  final List<OwnedKos> kos;
  final List<Kamar> rooms;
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

  /// Akun yang (akan) terhubung; hanya diisi setelah pemilik memastikan nama
  /// dan emailnya.
  late ({int id, String nama, String email, bool active})? _linked = _person?.userId == null
      ? null
      : (id: _person!.userId!, nama: _person!.userNama ?? 'Akun terhubung', email: _person!.userEmail ?? '', active: _person!.userActive);
  final _linkEmail = TextEditingController();
  String? _linkError;
  bool _linking = false;
  bool _saving = false;
  bool _submitted = false;

  /// Isi form saat dibuka, untuk mengenali perubahan yang belum disimpan.
  late final String _initial;
  String _snapshot() => [_nama.text, _hp.text, _asal.text, _masuk, _kosId, _kamarId, _linked?.id, _linkEmail.text].join('\n');

  @override
  void initState() {
    super.initState();
    _initial = _snapshot();
  }

  @override
  void dispose() {
    _nama.dispose();
    _hp.dispose();
    _asal.dispose();
    _linkEmail.dispose();
    super.dispose();
  }

  List<Kamar> get _roomOptions {
    if (_kosId == null) return const [];
    return widget.data.rooms
        .where((r) => r.kosId == _kosId && (_past ? r.id == _person!.kamarId : (r.available || r.id == _person?.kamarId)))
        .toList();
  }

  Future<void> _findAccount() async {
    if (_linking) return;
    final error = V.email(_linkEmail.text);
    if (error != null) {
      setState(() => _linkError = error);
      return;
    }
    setState(() {
      _linking = true;
      _linkError = null;
    });
    try {
      final found = await AppDatabase.instance.users
          .findLinkable(widget.userId, _linkEmail.text, exceptPenghuniId: _person?.id);
      if (!mounted) return;
      final ok = await showConfirmSheet(
        context,
        title: 'Hubungkan akun ini?',
        object: SheetObjectCard(title: found.nama, subtitle: found.email),
        message: 'Pastikan ini akun penghunimu. Orang ini akan melihat kamar, tagihan, dan kontak kos di Kos Saya.',
        confirmLabel: 'Ya, hubungkan',
      );
      if (!ok || !mounted) return;
      setState(() {
        _linked = (id: found.id, nama: found.nama, email: found.email, active: found.isActive);
        _linkEmail.clear();
      });
    } on DataException catch (e) {
      if (mounted) setState(() => _linkError = e.message);
    } finally {
      if (mounted) setState(() => _linking = false);
    }
  }

  List<Widget> _accountSection() => [
        if (_linked != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              InitialsAvatar(name: _linked!.nama, background: Colors.white, fontSize: 13),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_linked!.nama, style: T.s(14, weight: T.w600, height: 24)),
                  Text(_linked!.email, style: T.s(11, color: AppColors.subtle, height: 20)),
                  if (!_linked!.active) Text('Akun nonaktif', style: T.s(11, weight: T.w600, height: 20)),
                ]),
              ),
              if (!_past) TextLink(label: 'Lepas', onTap: () => setState(() => _linked = null), color: AppColors.inkMuted),
            ]),
          )
        else if (_past)
          Text('Tanpa akun terhubung.', style: T.body())
        else ...[
          AppTextField(
            controller: _linkEmail,
            label: 'Email akun pencari',
            required: false,
            hint: 'Minta email yang dipakai penghuni',
            keyboardType: TextInputType.emailAddress,
            maxLength: 120,
            onChanged: (_) {
              if (_linkError != null) setState(() => _linkError = null);
            },
            validator: (v) => (v ?? '').trim().isEmpty ? null : 'Tekan Cari akun untuk menghubungkan, atau kosongkan kolom ini.',
          ),
          if (_linkError != null) ...[
            const SizedBox(height: 8),
            Semantics(liveRegion: true, child: Text(_linkError!, style: T.s(12, height: 20))),
          ],
          const SizedBox(height: 12),
          PillButton(
            label: 'Cari akun',
            icon: 'search',
            variant: PillVariant.secondary,
            height: 44,
            fontSize: 12,
            loading: _linking,
            onPressed: _linking ? null : _findAccount,
          ),
        ],
        if (_editing && !_past && _person!.itemCount > 0 && _linked?.id != _person!.userId) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(18)),
            child: Text(
              'Ada ${_person!.itemCount} barang tercatat pada hunian ini. Barang tetap tersimpan di sini, jadi akun lain yang dihubungkan dapat melihat, mengubah, dan menghapusnya.',
              style: T.s(12, color: AppColors.inkMuted, height: 22),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Text(
          _past
              ? 'Hubungan akun disimpan sebagai riwayat.'
              : 'Satu akun hanya dapat terhubung ke satu penghuni aktif. Role akun tetap pencari kos.',
          style: T.s(11, color: AppColors.subtle, height: 20),
        ),
      ];

  Future<void> _save() async {
    setState(() => _submitted = true);
    if (!validateForm(_form)) return;
    setState(() => _saving = true);
    final input = PenghuniInput(
      kamarId: _kamarId!,
      nama: _nama.text,
      noHp: _hp.text,
      asal: _asal.text,
      tanggalMasuk: _masuk!,
      userId: _past ? _person!.userId : _linked?.id,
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
    String roomHint() {
      if (_past) return 'Kamar saat penghuni tinggal di kos.';
      if (_kosId == null) return 'Pilih kos terlebih dahulu.';
      if (rooms.isEmpty) return 'Belum ada kamar kosong di kos ini.';
      if (_editing && _kamarId != null && _kamarId != _person!.kamarId) {
        final room = rooms.firstWhere((r) => r.id == _kamarId);
        return 'Sewa ${Fmt.rupiah(room.harga)} / bulan berlaku mulai tagihan ${Fmt.month(Clock.monthOffset(Clock.currentMonth(), 1))}. '
            'Tagihan yang sudah ada tidak berubah. Deposit mengikuti kamar baru bila belum ada yang dicatat diterima.';
      }
      return _editing
          ? 'Kamar kosong dan kamar yang sedang ditempati penghuni ini tersedia untuk dipilih.'
          : 'Hanya kamar kosong yang dapat dipilih.';
    }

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
                    helper: _person?.akhirSewa == null ? null : 'Tanggal check-in kontrak tetap ${Fmt.date(_person!.tanggalMasuk)}.',
                    last: _past ? _person!.tanggalKeluar : Clock.today(),
                    validator: (v) {
                      if (_person?.akhirSewa != null && v != _person!.tanggalMasuk) {
                        return 'Tanggal check-in kontrak tidak dapat diubah.';
                      }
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
                    enabled: !_past && _kosId != null && _person?.akhirSewa == null,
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
                  ..._accountSection(),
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
      ),
    );
  }
}
