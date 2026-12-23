import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../models/kamar.dart';
import '../models/kos.dart';
import '../utils/formatters.dart';
import 'app_icon.dart';
import 'kos_image.dart';

/// Tombol hati di atas foto. Tersimpan = permukaan putih + ikon terisi.
class HeartButton extends StatelessWidget {
  const HeartButton({
    super.key,
    required this.saved,
    required this.onPressed,
    required this.name,
    this.onPhoto = false,
    this.size = 40,
    this.iconSize = 20,
  });
  final bool saved;
  final VoidCallback onPressed;
  final String name;

  /// Varian transparan di atas foto (stack Beranda & hero detail).
  final bool onPhoto;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final Color bg;
    final Color fg;
    if (onPhoto) {
      bg = saved ? Colors.white : Colors.white.withValues(alpha: .18);
      fg = saved ? AppColors.inkStrong : Colors.white;
    } else {
      bg = Colors.white.withValues(alpha: .9);
      fg = AppColors.inkStrong;
    }
    return Semantics(
      button: true,
      toggled: saved,
      label: saved ? 'Hapus simpanan $name' : 'Simpan $name',
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: bg,
        shape: CircleBorder(
            side: onPhoto ? BorderSide(color: Colors.white.withValues(alpha: .2)) : BorderSide.none),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(child: AppIcon('heart', size: iconSize, color: fg, filled: saved, strokeWidth: 1.7)),
          ),
        ),
      ),
    );
  }
}

/// Kartu kos pencari (Cari/Beranda/Favorit): foto 1.7, rating, tipe, lokasi,
/// nama, harga kamar termurah yang cocok, luas · KM.
class KosCard extends StatelessWidget {
  const KosCard({
    super.key,
    required this.listing,
    required this.saved,
    required this.onOpen,
    required this.onFavorite,
    this.matchedRooms,
    this.note,
  });

  final KosListing listing;
  final bool saved;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;
  final List<Kamar>? matchedRooms;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final kos = listing.kos;
    final rooms = matchedRooms ?? listing.emptyRooms;
    Kamar? cheapest;
    for (final r in rooms) {
      if (cheapest == null || r.harga < cheapest.harga) cheapest = r;
    }
    final rating = listing.ratingAvg;
    final size = kos.luasKamar;
    final roomInfo = cheapest == null ? 'Cek ketersediaan' : (cheapest.kmDalam ? 'KM dalam' : 'KM luar');
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.borderCard),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.7,
                child: Stack(
                  children: [
                    Positioned.fill(child: KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}')),
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .95), borderRadius: BorderRadius.circular(99)),
                        child: rating == null
                            ? Text('Belum ada ulasan', style: T.s(11, weight: T.w500, color: AppColors.toast, height: 16))
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                const AppIcon('star', size: 12, color: AppColors.toast, filled: true),
                                const SizedBox(width: 4),
                                Text(Fmt.rating(rating),
                                    style: T.s(11, weight: T.w500, color: AppColors.toast, height: 16)),
                                Text(' (${listing.reviewCount})', style: T.s(11, color: AppColors.inkMuted, height: 16)),
                              ]),
                      ),
                    ),
                    Positioned(right: 12, top: 12, child: HeartButton(saved: saved, onPressed: onFavorite, name: kos.nama)),
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .9), borderRadius: BorderRadius.circular(99)),
                        child: Text(kos.jenis, style: T.s(10, weight: T.w500, color: AppColors.inkStrong, height: 16)),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const AppIcon('pin', size: 12, color: AppColors.inkMuted),
                      const SizedBox(width: 4),
                      Expanded(child: Text(kos.locationLabel, style: T.s(11, color: AppColors.inkMuted, height: 16))),
                    ]),
                    const SizedBox(height: 4),
                    Text(kos.nama, style: T.s(17, weight: T.w600, height: 24, spacing: -.4)),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: cheapest == null
                              ? Text('Kamar sedang penuh', style: T.s(14, weight: T.w500, color: AppColors.secondary))
                              : Text.rich(TextSpan(children: [
                                  TextSpan(
                                      text: Fmt.rupiah(cheapest.harga),
                                      style: T.s(18, weight: T.w600, height: 24, spacing: -.5)),
                                  TextSpan(text: ' / bulan', style: T.s(11, color: AppColors.inkMuted)),
                                ])),
                        ),
                        Text(
                          size != null ? '$size m² · $roomInfo' : roomInfo,
                          style: T.s(11, color: AppColors.inkMuted, height: 20),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (note != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Text(note!, style: T.s(11, color: AppColors.inkMuted, height: 20)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
