import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/kos_dao.dart';
import '../../models/kos.dart';
import '../../utils/photo_storage.dart';
import '../../utils/validators.dart';
import '../../widgets/actions.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/kos_image.dart';
import '../../widgets/map_widgets.dart';
import '../../widgets/sheet.dart';

/// Form Kos (KOS-1, KOS-4..6): foto (galeri/kamera, dikompres, disalin ke
/// penyimpanan aplikasi), nama, tipe, WhatsApp, wilayah, alamat, titik peta.
class KosFormPage extends StatelessWidget {
  const KosFormPage({super.key, this.kosId});
  final int? kosId;

  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    if (kosId == null) return _KosForm(userId: user.id, kos: null);
    return DataLoader<Kos>(
      deps: [kosId, user.id],
      load: () => AppDatabase.instance.kos.getOwned(user.id, kosId!),
      loading: const Scaffold(body: LoadingView()),
      deniedBuilder: (context, error) => Scaffold(
        body: SafeArea(
          child: ListView(children: [
            PageHeader(title: 'Ubah Kos', onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: gutter(context)),
              child: EmptyState(
                icon: 'house',
                title: 'Kos tidak tersedia.',
                message: 'Pilih kos milikmu dari daftar untuk mengubah informasinya.',
                action: PillButton(label: 'Kembali ke daftar', onPressed: () => Navigator.of(context).maybePop()),
              ),
            ),
          ]),
        ),
      ),
      builder: (context, kos) => _KosForm(userId: user.id, kos: kos),
    );
  }
}

class _KosForm extends StatefulWidget {
  const _KosForm({required this.userId, required this.kos});
  final int userId;
  final Kos? kos;
  @override
  State<_KosForm> createState() => _KosFormState();
}

class _KosFormState extends State<_KosForm> {
  final _form = GlobalKey<FormState>();
  final _mapKey = GlobalKey<MapPickerState>();
  late final _name = TextEditingController(text: widget.kos?.nama ?? '');
  late final _wa = TextEditingController(text: widget.kos?.noWa ?? '');
  late final _address = TextEditingController(text: widget.kos?.alamat ?? '');
  late final _desc = TextEditingController(text: widget.kos?.deskripsi ?? '');
  late final _size = TextEditingController(text: widget.kos?.luasKamar?.toString() ?? '');
  late final _lat = TextEditingController(text: widget.kos?.latitude.toStringAsFixed(6) ?? '');
  late final _lng = TextEditingController(text: widget.kos?.longitude.toStringAsFixed(6) ?? '');
  late String? _type = widget.kos?.jenis;
  late String? _city = widget.kos?.kota;
  late LatLng? _point = widget.kos == null ? null : LatLng(widget.kos!.latitude, widget.kos!.longitude);

  /// Foto tersimpan saat ini (path DB) dan foto baru yang belum disimpan.
  late String? _photo = widget.kos?.fotoPath;
  XFile? _picked;
  String _photoStatus = 'Foto opsional. Pilih dari galeri atau ambil dengan kamera.';
  String? _photoError;
  bool _processing = false;
  bool _saving = false;
  bool _submitted = false;

  bool get _editing => widget.kos != null;

  @override
  void dispose() {
    for (final c in [_name, _wa, _address, _desc, _size, _lat, _lng]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_processing) return;
    setState(() {
      _processing = true;
      _photoError = null;
      _photoStatus = 'Menyiapkan foto…';
    });
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 78);
      if (!mounted) return;
      if (file == null) {
        setState(() => _photoStatus = _picked != null || _photo != null ? 'Foto siap digunakan.' : 'Foto opsional.');
        return;
      }
      setState(() {
        _picked = file;
        _photoStatus = 'Foto siap digunakan. Tersimpan saat kamu menekan Simpan.';
      });
    } on PlatformException {
      if (mounted) {
        setState(() {
          _photoError = source == ImageSource.camera
              ? 'Kamera tidak dapat dibuka. Periksa izin kamera lalu coba lagi.'
              : 'Galeri tidak dapat dibuka. Periksa izin akses foto lalu coba lagi.';
          _photoStatus = 'Foto opsional.';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _photoError = 'Foto tidak dapat dibuka. Coba gambar lainnya.');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  void _removePhoto() {
    setState(() {
      _picked = null;
      _photo = null;
      _photoStatus = 'Tanpa foto, kos akan memakai gambar pengganti.';
    });
  }

  void _setPoint(LatLng point, {bool recenter = false}) {
    setState(() {
      _point = point;
      _lat.text = point.latitude.toStringAsFixed(6);
      _lng.text = point.longitude.toStringAsFixed(6);
    });
    if (recenter) _mapKey.currentState?.recenter(point);
  }

  void _manualPoint() {
    final lat = double.tryParse(_lat.text.trim());
    final lng = double.tryParse(_lng.text.trim());
    if (V.validPoint(lat, lng)) {
      setState(() => _point = LatLng(lat!, lng!));
      _mapKey.currentState?.recenter(LatLng(lat!, lng!));
    }
  }

  Future<void> _save() async {
    setState(() => _submitted = true);
    final valid = _form.currentState?.validate() ?? false;
    if (!valid || _processing) return;
    setState(() => _saving = true);
    final db = AppDatabase.instance;
    String? newCopy;
    try {
      if (_picked != null) newCopy = await PhotoStorage.save(_picked!.path);
      final input = KosInput(
        nama: _name.text,
        alamat: _address.text,
        kota: _city!,
        jenis: _type!,
        noWa: _wa.text,
        latitude: double.parse(_lat.text.trim()),
        longitude: double.parse(_lng.text.trim()),
        fotoPath: newCopy ?? _photo,
        deskripsi: _desc.text,
        luasKamar: int.tryParse(_size.text.trim()),
      );
      if (!mounted) return;
      final ok = await runAction(context, () async {
        if (_editing) {
          final old = await db.kos.update(widget.userId, widget.kos!.id, input);
          if (old != null && await db.kos.photoUsage(old) == 0) await PhotoStorage.deleteIfOwned(old);
        } else {
          await db.kos.create(widget.userId, input);
        }
      });
      if (!mounted) return;
      if (ok) {
        AppScope.read(context).bump();
        Navigator.of(context).pop();
        showToast(_editing ? 'Perubahan kos disimpan.' : 'Kos baru ditambahkan.');
      } else if (newCopy != null) {
        await PhotoStorage.deleteIfOwned(newCopy);
      }
    } catch (_) {
      if (newCopy != null) await PhotoStorage.deleteIfOwned(newCopy);
      showToast('Foto tidak dapat disimpan ke penyimpanan aplikasi. Coba lagi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    final hasPhoto = _picked != null || _photo != null;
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
                title: _editing ? 'Ubah Kos' : 'Tambah Kos',
                subtitle: 'Tempat nyaman dimulai dari sini.',
                backLabel: 'Kembali ke daftar kos',
                onBack: () => Navigator.of(context).maybePop(),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: g),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  // ------------------------------------------------ Foto
                  ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: AspectRatio(
                      aspectRatio: 1.65,
                      child: Stack(fit: StackFit.expand, children: [
                        if (_picked != null)
                          Image.file(File(_picked!.path), fit: BoxFit.cover, errorBuilder: (_, _, _) => const KosPlaceholder())
                        else
                          KosImage(path: _photo, semanticLabel: 'Preview foto utama kos'),
                        Positioned(left: 12, bottom: 12, child: SoftBadge('Foto utama', background: Colors.white.withValues(alpha: .95))),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(
                      child: PillButton(
                        label: 'Pilih foto',
                        icon: 'plus',
                        variant: PillVariant.secondary,
                        height: 44,
                        fontSize: 12,
                        expand: true,
                        onPressed: _processing ? null : () => _pick(ImageSource.gallery),
                      ),
                    ),
                    const SizedBox(width: 8),
                    PillButton(
                      label: 'Ambil foto',
                      variant: PillVariant.secondary,
                      height: 44,
                      fontSize: 12,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      onPressed: _processing ? null : () => _pick(ImageSource.camera),
                    ),
                    if (hasPhoto) TextLink(label: 'Hapus', onTap: _removePhoto, color: AppColors.inkMuted),
                  ]),
                  const SizedBox(height: 8),
                  Semantics(liveRegion: true, child: Text(_photoStatus, style: T.s(11, color: AppColors.subtle, height: 20))),
                  if (_photoError != null) Text(_photoError!, style: T.s(12, height: 20)),
                  const SizedBox(height: 28),
                  // ------------------------------------------ Informasi
                  Text('Kenalkan kosmu', style: T.section()),
                  const SizedBox(height: 4),
                  Text('Informasi yang membantu calon penghuni mengenal tempatmu.', style: T.s(12, color: AppColors.inkMuted, height: 24)),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _name,
                    label: 'Nama kos',
                    hint: 'Contoh: Kos Teduh Renon',
                    maxLength: 80,
                    validator: (v) => V.requiredText(v, 'Nama kos', max: 80) == null ? null : 'Isi nama kos, maksimal 80 karakter.',
                  ),
                  const SizedBox(height: 20),
                  FormField<String>(
                    validator: (_) => V.kosType(_type),
                    builder: (state) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const FieldLabel('Tipe kos'),
                      const SizedBox(height: 12),
                      Row(children: [
                        for (final t in Ref.kosTypes) ...[
                          if (t != Ref.kosTypes.first) const SizedBox(width: 8),
                          Expanded(
                            child: _TypeTile(
                              type: t,
                              selected: _type == t,
                              onTap: () {
                                setState(() => _type = t);
                                state.didChange(t);
                                if (state.hasError) state.validate();
                              },
                            ),
                          ),
                        ],
                      ]),
                      if (state.hasError) ...[const SizedBox(height: 8), Text(state.errorText!, style: T.s(12, height: 20))],
                    ]),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _wa,
                    label: 'WhatsApp pengelola',
                    hint: 'Contoh: 081234567890',
                    keyboardType: TextInputType.phone,
                    maxLength: 18,
                    helper: 'Nomor ini digunakan calon penghuni untuk menghubungimu.',
                    validator: (v) => V.phone(v, label: 'nomor WhatsApp'),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _desc,
                    label: 'Deskripsi singkat',
                    required: false,
                    hint: 'Suasana, kebutuhan harian di sekitar, aturan singkat…',
                    maxLines: 4,
                    maxLength: 600,
                    validator: (v) => (v ?? '').trim().length > 600 ? 'Deskripsi maksimal 600 karakter.' : null,
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _size,
                    label: 'Luas kamar (m²)',
                    required: false,
                    hint: 'Contoh: 16',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 3,
                    helper: 'Opsional. Ditampilkan pada kartu dan detail kos.',
                    validator: (v) {
                      final t = (v ?? '').trim();
                      if (t.isEmpty) return null;
                      final n = int.tryParse(t);
                      return n == null || n < 1 || n > 500 ? 'Isi luas antara 1 dan 500 m².' : null;
                    },
                  ),
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 24),
                  // ---------------------------------------------- Lokasi
                  Text('Di mana lokasinya?', style: T.section()),
                  const SizedBox(height: 20),
                  SelectField<String>(
                    label: 'Kabupaten / kota',
                    value: _city,
                    hint: 'Pilih wilayah di Bali',
                    options: [for (final c in Ref.baliRegions) SelectOption(c, c)],
                    validator: V.region,
                    onChanged: (v) => setState(() => _city = v),
                  ),
                  const SizedBox(height: 20),
                  AppTextField(
                    controller: _address,
                    label: 'Alamat lengkap',
                    hint: 'Nama jalan, nomor, desa atau kelurahan, kabupaten',
                    maxLines: 3,
                    maxLength: 240,
                    helper: 'Contoh: Jl. Tukad Yeh Aya No. 12, Renon, Denpasar',
                    validator: (v) => V.requiredText(v, 'Alamat', max: 240) == null ? null : 'Isi alamat lengkap, maksimal 240 karakter.',
                  ),
                  const SizedBox(height: 20),
                  const FieldLabel('Titik lokasi'),
                  const SizedBox(height: 4),
                  Text('Ketuk peta untuk memasang pin. Ketuk lokasi lain untuk memindahkannya.',
                      style: T.s(11, color: AppColors.subtle, height: 24)),
                  const SizedBox(height: 12),
                  MapPicker(
                    key: _mapKey,
                    point: _point,
                    onChanged: (p) => _setPoint(p),
                    onInvalid: () => showToast('Pilih titik dalam wilayah Bali.'),
                  ),
                  const SizedBox(height: 8),
                  Text('Peta memerlukan internet · © OpenStreetMap', style: T.s(10, color: AppColors.subtle, height: 20)),
                  const SizedBox(height: 4),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _point == null
                          ? 'Belum ada titik dipilih.'
                          : 'Titik dipilih: ${_point!.latitude.toStringAsFixed(6)}, ${_point!.longitude.toStringAsFixed(6)}',
                      style: T.s(11, color: AppColors.secondary, height: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  FormField<String>(
                    validator: (_) {
                      final lat = double.tryParse(_lat.text.trim());
                      final lng = double.tryParse(_lng.text.trim());
                      return V.validPoint(lat, lng) ? null : 'Pilih titik lokasi kos di wilayah Bali.';
                    },
                    builder: (state) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: _coordField('Latitude', _lat, '-8.685400', state)),
                        const SizedBox(width: 12),
                        Expanded(child: _coordField('Longitude', _lng, '115.232200', state)),
                      ]),
                      if (state.hasError) ...[const SizedBox(height: 8), Text(state.errorText!, style: T.s(12, height: 20))],
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text('Isi koordinat secara manual jika peta belum termuat.', style: T.s(10, color: AppColors.subtle, height: 20)),
                  const SizedBox(height: 16),
                  Text('Periksa kembali alamat dan titik lokasi sebelum menyimpan.', style: T.s(11, color: AppColors.subtle, height: 24)),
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
            label: _editing ? 'Simpan Perubahan' : 'Simpan Kos',
            expand: true,
            loading: _saving,
            onPressed: (_saving || _processing) ? null : _save,
          ),
        ),
      ]),
    );
  }

  Widget _coordField(String label, TextEditingController c, String hint, FormFieldState<String> state) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.s(11, color: AppColors.inkMuted)),
        const SizedBox(height: 8),
        TextField(
          controller: c,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[-0-9.]')), LengthLimitingTextInputFormatter(12)],
          style: T.s(13, height: 24),
          decoration: fieldDecoration(hint: hint),
          onChanged: (_) {
            _manualPoint();
            if (state.hasError) state.validate();
          },
        ),
      ]);
}

class _TypeTile extends StatelessWidget {
  const _TypeTile({required this.type, required this.selected, required this.onTap});
  final String type;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.ink;
    return Semantics(
      selected: selected,
      button: true,
      label: 'Tipe kos $type',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.inkStrong : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: BorderSide(color: selected ? AppColors.inkStrong : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: onTap,
          child: SizedBox(
            height: 80,
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              AppIcon(AppIcon.forKosType(type), size: 20, color: fg),
              const SizedBox(height: 8),
              Text(type, style: T.s(12, color: fg)),
            ]),
          ),
        ),
      ),
    );
  }
}
