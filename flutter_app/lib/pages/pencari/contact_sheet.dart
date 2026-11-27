import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/kamar.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/actions.dart';
import '../../widgets/common.dart';
import '../../widgets/sheet.dart';

/// Sheet "Hubungi pengelola" (CRI-5): pratinjau pesan awal lalu membuka
/// WhatsApp sebagai draf. Tidak mengirim otomatis, tidak ada booking.
Future<void> showContactSheet(
  BuildContext context, {
  required Kos kos,
  required String ownerNama,
  Kamar? room,
  String? residentName,
  String? topic,
}) {
  final String message;
  if (residentName != null) {
    message = 'Halo, saya $residentName, penghuni kamar ${room?.nomor ?? ''} di ${kos.nama}. '
        'Saya ingin menanyakan informasi terkait kos.';
  } else if (topic != null) {
    message = 'Halo, saya tertarik dengan ${kos.nama} di ${kos.locationLabel}. Saya ingin menanyakan $topic.';
  } else {
    message = 'Halo, saya tertarik dengan ${kos.nama} di ${kos.locationLabel}.'
        '${room != null ? ' Saya ingin menanyakan kamar ${room.nomor} (${Fmt.rupiah(room.harga)}/bulan).' : ''}'
        ' Apakah kamar masih tersedia dan kapan saya bisa survei?';
  }
  return showAppSheet<void>(
    context,
    title: 'Hubungi pengelola',
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('$ownerNama · ${kos.nama}${room != null ? ' · Kamar ${room.nomor}' : ''}',
            style: T.s(13, color: AppColors.inkMuted, height: 24)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.placeholder, borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('PESAN AWAL', style: T.s(10, color: AppColors.subtle2, spacing: 1.4)),
            const SizedBox(height: 8),
            Text(message, style: T.s(13, color: AppColors.ink, height: 24)),
          ]),
        ),
        const SizedBox(height: 16),
        InfoRow(label: 'WhatsApp pengelola', value: kos.noWa, fontSize: 13),
        const SizedBox(height: 20),
        PillButton(
          label: 'Buka WhatsApp',
          icon: 'chat',
          expand: true,
          onPressed: () {
            Navigator.of(ctx).pop();
            openExternal(waUrl(kos.noWa, message), failMessage: 'WhatsApp tidak dapat dibuka di perangkat ini.');
          },
        ),
        const SizedBox(height: 12),
        Text('Pesan dibuka sebagai draf, tidak dikirim otomatis.',
            textAlign: TextAlign.center, style: T.s(10, color: AppColors.faint, height: 16)),
      ],
    ),
  );
}
