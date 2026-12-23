import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../database/db_helper.dart';
import '../database/penghuni_dao.dart';
import '../utils/formatters.dart';

/// Ringkasan uang sebelum check-out: sisa tagihan, deposit yang masih
/// dipegang, dan tagihan yang dihapus pada tanggal keluar [date].
class CheckoutImpactView extends StatefulWidget {
  const CheckoutImpactView({super.key, required this.penghuniId, required this.date});
  final int penghuniId;
  final String date;
  @override
  State<CheckoutImpactView> createState() => _CheckoutImpactViewState();
}

class _CheckoutImpactViewState extends State<CheckoutImpactView> {
  late final Future<CheckoutImpact> _impact =
      AppDatabase.instance.penghuni.checkoutImpact(AppScope.read(context).user!.id, widget.penghuniId);

  @override
  Widget build(BuildContext context) => FutureBuilder<CheckoutImpact>(
        future: _impact,
        builder: (context, snapshot) {
          final impact = snapshot.data;
          final lines = impact == null
              ? [snapshot.hasError ? 'Ringkasan tagihan belum dapat dimuat. Periksa di Tagihan Sewa.' : 'Memeriksa tagihan dan deposit…']
              : impact.lines(widget.date);
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(18)),
            child: Semantics(
              liveRegion: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sebelum dikonfirmasi', style: T.s(13, weight: T.w600)),
                for (final line in lines) ...[
                  const SizedBox(height: 6),
                  Text(line, style: T.s(12, color: AppColors.inkMuted, height: 20)),
                ],
              ]),
            ),
          );
        },
      );
}

extension on CheckoutImpact {
  List<String> lines(String date) {
    final due = outstanding(date);
    final gone = removed(date);
    final prepaid = prepaidAfter(date);
    return [
      due > 0 ? 'Sisa tagihan ${Fmt.rupiah(due)}. Tetap tercatat di Tagihan Sewa setelah keluar.' : 'Tidak ada sisa tagihan.',
      if (depositHeld > 0) 'Deposit yang masih dipegang ${Fmt.rupiah(depositHeld)}. Catat pengembaliannya di Catatan Deposit.',
      if (gone.isNotEmpty)
        '${gone.length} tagihan belum dibayar senilai ${Fmt.rupiah(gone.fold(0, (sum, t) => sum + t.jumlah))} dihapus karena periodenya belum dimulai pada tanggal keluar.',
      if (prepaid > 0) '${Fmt.rupiah(prepaid)} sudah dibayar untuk periode setelah tanggal keluar. Selesaikan langsung dengan penghuni.',
      'Tanggal keluar tidak dapat diubah setelah dikonfirmasi.',
    ];
  }
}
