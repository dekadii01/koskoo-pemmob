import 'dart:io';

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../utils/photo_storage.dart';
import 'app_icon.dart';

/// Foto kos dari tiga sumber, dengan fallback bertingkat:
///
/// 1. `asset:<kunci>` → `assets/images/kos-<kunci>.jpg` (foto seed paket,
///    tampil offline). Bila file belum ada di paket → URL ilustrasi yang sama
///    dengan prototipe → placeholder.
/// 2. Nama file → foto unggahan di penyimpanan aplikasi ([PhotoStorage]).
/// 3. null → placeholder rumah monokrom.
class KosImage extends StatelessWidget {
  const KosImage({super.key, required this.path, this.fit = BoxFit.cover, this.semanticLabel});

  final String? path;
  final BoxFit fit;
  final String? semanticLabel;

  /// URL ilustrasi yang dipakai index.html (lihat assets/sources.md).
  static const remote = {
    'teduh': 'https://images.rukita.co/buildings/building/68c15756-d41.jpg?tr=w-1200',
    'ruang': 'https://images.rukita.co/buildings/building/Rukita-Hidup-Baru-Radio-Dalam_Januari2020_49_edited.jpg?tr=w-1200',
    'sela': 'https://images.rukita.co/buildings/building/60827562-b14.jpg?tr=w-1200',
  };

  static const assetKeys = ['teduh', 'ruang', 'sela'];

  static String assetPath(String key) => 'assets/images/kos-$key.jpg';

  /// Lebar decode yang cukup untuk `BoxFit.cover` pada kotak [box], dengan
  /// asumsi foto lanskap ~16:9 (foto seed) atau potret (unggahan). Null bila
  /// tidak perlu dibatasi (foto sumber maks. ~1280 px).
  static int? decodeWidth(BoxConstraints box, double dpr) {
    if (!box.hasBoundedWidth || !box.hasBoundedHeight) return null;
    final needed = (box.maxWidth > box.maxHeight * 1.78 ? box.maxWidth : box.maxHeight * 1.78) * dpr;
    if (!needed.isFinite || needed <= 0 || needed >= 1280) return null;
    return needed.ceil();
  }

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Semantics(
      image: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: SizedBox.expand(
        child: LayoutBuilder(builder: (context, box) => _image(decodeWidth(box, dpr))),
      ),
    );
  }

  /// Gambar didecode seukuran tampilan (cacheWidth) agar thumbnail dan
  /// kartu tidak mendecode foto penuh, sehingga scroll lebih ringan.
  Widget _image(int? cacheWidth) {
    final value = path;
    if (value == null || value.isEmpty) return const KosPlaceholder();
    if (value.startsWith('asset:')) {
      final key = value.substring(6);
      return Image.asset(
        assetPath(key),
        fit: fit,
        cacheWidth: cacheWidth,
        gaplessPlayback: true,
        errorBuilder: (context, error, stack) => remote[key] == null
            ? const KosPlaceholder()
            : Image.network(
                remote[key]!,
                fit: fit,
                cacheWidth: cacheWidth,
                gaplessPlayback: true,
                loadingBuilder: (context, child, progress) =>
                    progress == null ? child : const ColoredBox(color: Color(0xFFE5E5E5)),
                errorBuilder: (context, error, stack) => const KosPlaceholder(),
              ),
      );
    }
    return Image.file(
      File(PhotoStorage.resolve(value)),
      fit: fit,
      cacheWidth: cacheWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, stack) => const KosPlaceholder(),
    );
  }
}

class KosPlaceholder extends StatelessWidget {
  const KosPlaceholder({super.key});
  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: AppColors.placeholder,
        child: Center(child: AppIcon('house', size: 40, color: Color(0xFFB7B7B7), strokeWidth: 1.4)),
      );
}
