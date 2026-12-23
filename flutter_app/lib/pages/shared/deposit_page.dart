import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../database/deposit_dao.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/data_loader.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';

class DepositPage extends StatelessWidget {
  const DepositPage({super.key, this.owner = false});
  final bool owner;
  @override
  Widget build(BuildContext context) {
    final user = AppScope.of(context).user;
    if (user == null) return const SizedBox.shrink();
    return Scaffold(body: SafeArea(child: DataLoader<List<DepositRecord>>(
      deps: [user.id, owner], load: () => AppDatabase.instance.deposit.list(user.id, owner: owner),
      builder: (context, rows) => ListView(padding: const EdgeInsets.only(bottom: 32), children: [
        PageHeader(title: 'Catatan Deposit', onBack: () => Navigator.of(context).maybePop()),
        Padding(padding: EdgeInsets.symmetric(horizontal: gutter(context)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ini catatan uang yang diterima/dikembalikan langsung. Tidak memproses transfer, potongan, atau refund otomatis.', style: T.body()),
            const SizedBox(height: 16),
            if (rows.isEmpty) const EmptyState(icon: 'receipt', title: 'Tidak ada deposit tercatat.',
              message: 'Deposit mengikuti kesepakatan saat pengajuan sewa. Data hunian lama tidak diberi kewajiban deposit baru.'),
            for (final row in rows) ...[
              Container(padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(24)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('${row.kos} · Kamar ${row.kamar}', style: T.label()),
                  if (owner) Text(row.nama, style: T.body()),
                  Text(row.keluar == null ? 'Hunian aktif' : 'Keluar ${Fmt.date(row.keluar)}', style: T.meta()),
                  Text('Disepakati ${Fmt.rupiah(row.wajib)}\nDiterima ${Fmt.rupiah(row.diterima)}\n'
                    'Dikembalikan ${Fmt.rupiah(row.dikembalikan)}\nMasih dipegang ${Fmt.rupiah(row.diterima - row.dikembalikan)}', style: T.body()),
                  if (row.catatan.isNotEmpty) Text('Catatan: ${row.catatan}', style: T.body()),
                  if (owner) PillButton(label: 'Catat penerimaan/pengembalian', expand: true,
                    onPressed: () async {
                      final saved = await showAppSheet<bool>(context, title: 'Perbarui catatan deposit', builder: (_) => _DepositForm(row: row));
                      if (saved == true && context.mounted) AppScope.read(context).bump();
                    }),
                ])),
              const SizedBox(height: 12),
            ],
          ])),
      ]),
    )));
  }
}

class _DepositForm extends StatefulWidget {
  const _DepositForm({required this.row});
  final DepositRecord row;
  @override
  State<_DepositForm> createState() => _DepositFormState();
}
class _DepositFormState extends State<_DepositForm> {
  final _form = GlobalKey<FormState>();
  late final _received = TextEditingController(text: '${widget.row.diterima}');
  late final _refunded = TextEditingController(text: '${widget.row.dikembalikan}');
  late final _note = TextEditingController(text: widget.row.catatan);
  bool _busy = false;
  String? _error;
  @override
  void dispose() { _received.dispose(); _refunded.dispose(); _note.dispose(); super.dispose(); }
  Future<void> _save() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    setState(() { _busy = true; _error = null; });
    final owner = AppScope.read(context).user!.id;
    final ok = await runAction(context, () => AppDatabase.instance.deposit.update(owner, widget.row.id,
      int.parse(_received.text), int.parse(_refunded.text), _note.text),
      onError: (message) { if (mounted) setState(() => _error = message); });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) { Navigator.of(context).pop(true); showToast('Catatan deposit disimpan.'); }
  }
  @override
  Widget build(BuildContext context) => Form(key: _form,
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Deposit disepakati ${Fmt.rupiah(widget.row.wajib)}. Isi total kumulatif uang yang benar-benar diterima dan dikembalikan.', style: T.body()),
      const SizedBox(height: 16),
      for (final isRefund in [false, true]) ...[
        AppTextField(controller: isRefund ? _refunded : _received,
          label: isRefund ? 'Total sudah dikembalikan' : 'Total sudah diterima',
          enabled: !_busy, keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly], maxLength: 10,
          validator: (v) {
            final amount = int.tryParse(v ?? '');
            final limit = isRefund ? int.tryParse(_received.text) ?? 0 : widget.row.wajib;
            return amount == null || amount < 0 || amount > limit ? 'Isi nominal 0 sampai ${Fmt.rupiah(limit)}.' : null;
          }),
        const SizedBox(height: 16),
      ],
      AppTextField(controller: _note, label: 'Catatan kesepakatan', required: false, maxLength: 300, maxLines: 3, enabled: !_busy),
      if (_error != null) ...[
        const SizedBox(height: 12),
        Semantics(liveRegion: true, child: Text(_error!, style: T.label())),
      ],
      const SizedBox(height: 20),
      PillButton(label: 'Simpan catatan', expand: true, loading: _busy, onPressed: _busy ? null : _save),
    ]));
}
