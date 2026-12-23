import 'package:flutter/material.dart';
import '../../app/theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';

Future<String?> askCancellationReason(BuildContext context, {bool noShow = false}) =>
  showAppSheet<String>(context, title: noShow ? 'Catat tidak datang?' : 'Batalkan pengajuan/reservasi?',
    builder: (_) => _ReasonForm(noShow: noShow));

class _ReasonForm extends StatefulWidget {
  const _ReasonForm({required this.noShow});
  final bool noShow;
  @override
  State<_ReasonForm> createState() => _ReasonFormState();
}
class _ReasonFormState extends State<_ReasonForm> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  @override
  void dispose() { _reason.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Form(key: _form,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.noShow ? 'Pastikan calon penghuni tidak jadi datang sebelum melepas reservasi.'
        : 'Reservasi dilepas setelah pembatalan. Jelaskan alasannya agar kedua pihak memiliki catatan.', style: T.body()),
      Text('Tidak ada denda atau pengembalian dana otomatis. Dana yang sudah diterima diselesaikan langsung.', style: T.body()),
      const SizedBox(height: 16),
      AppTextField(controller: _reason, label: 'Alasan', maxLength: 240, maxLines: 3,
        validator: (v) => V.requiredText(v, 'Alasan', max: 240)),
      const SizedBox(height: 20),
      PillButton(label: widget.noShow ? 'Tidak datang, lepas reservasi' : 'Batalkan pengajuan/reservasi', expand: true,
        onPressed: () { if (_form.currentState?.validate() ?? false) Navigator.of(context).pop(_reason.text.trim()); }),
    ]));
}
