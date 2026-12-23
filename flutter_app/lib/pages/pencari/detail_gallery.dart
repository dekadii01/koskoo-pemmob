import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/common.dart';
import '../../widgets/kos_image.dart';

/// Foto untuk galeri Detail Kos (maks. 3): foto kos, lalu foto ilustrasi.
/// Kos tanpa foto hanya memakai ilustrasi; gambar pengganti tidak dihitung.
List<GalleryPhoto> galleryFor(Kos kos) {
  final own = kos.fotoPath;
  final uploaded = own != null && own.isNotEmpty && !own.startsWith('asset:');
  final seeds = [
    if (own != null && own.startsWith('asset:')) own,
    for (final key in KosImage.assetKeys)
      if ('asset:$key' != own) 'asset:$key',
  ];
  const labels = ['Kamar utama', 'Sudut belajar', 'Sudut kamar'];
  return [
    if (uploaded) GalleryPhoto(own, 'Foto dari pengelola', fromOwner: true),
    for (final (i, path) in seeds.take(uploaded ? 2 : 3).indexed)
      GalleryPhoto(path, uploaded ? 'Ilustrasi ${labels[i + 1].toLowerCase()}' : labels[i]),
  ];
}

/// Satu foto galeri beserta asalnya.
class GalleryPhoto {
  const GalleryPhoto(this.path, this.label, {this.fromOwner = false});
  final String path;
  final String label;
  final bool fromOwner;
}

/// Galeri bottom sheet varian foto tanpa handle (design.md "Dialog").
void showGallery(BuildContext context, String kosName, List<GalleryPhoto> photos, int initial) {
  FocusManager.instance.primaryFocus?.unfocus();
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    barrierColor: const Color(0x661A1A1A),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    clipBehavior: Clip.antiAlias,
    builder: (_) => _Gallery(kosName: kosName, photos: photos, initial: initial),
  );
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.kosName, required this.photos, required this.initial});
  final String kosName;
  final List<GalleryPhoto> photos;
  final int initial;
  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  late int _index = widget.initial;
  late final PageController _page = PageController(initialPage: widget.initial);

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int index) {
    final n = widget.photos.length;
    final next = (index + n) % n;
    if (MediaQuery.disableAnimationsOf(context)) {
      _page.jumpToPage(next);
    } else {
      _page.animateToPage(next, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final height = MediaQuery.sizeOf(context).height * .52;
    return SingleChildScrollView(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          height: height.clamp(240, 460),
          child: Stack(children: [
            PageView.builder(
              controller: _page,
              itemCount: photos.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (_, i) => KosImage(path: photos[i].path, semanticLabel: photos[i].label),
            ),
            Positioned(
              left: 20,
              top: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0x59262626),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: .25)),
                ),
                child: Text('${Fmt.twoDigits(_index + 1)} / ${Fmt.twoDigits(photos.length)}',
                    style: T.s(11, weight: T.w500, color: Colors.white, height: 20)),
              ),
            ),
            Positioned(
              right: 16,
              top: 16,
              child: CircleIconButton(
                icon: 'close',
                size: 40,
                iconSize: 16,
                label: 'Tutup',
                background: Colors.white.withValues(alpha: .8),
                border: const Color(0xFFE9E9E9),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
          ]),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, bottom > 28 ? bottom : 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('SUDUT KAMAR', style: T.s(10, weight: T.w500, color: const Color(0xFF909090), spacing: 1.8, height: 16)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: Text(photos[_index].label, style: T.s(26, weight: T.w500, color: AppColors.toast, height: 32, spacing: -.8))),
              CircleIconButton(
                icon: 'back',
                size: 40,
                iconSize: 16,
                label: 'Foto sebelumnya',
                background: Colors.white,
                border: AppColors.border,
                onPressed: () => _go(_index - 1),
              ),
              const SizedBox(width: 8),
              CircleIconButton(
                icon: 'arrow',
                size: 40,
                iconSize: 16,
                label: 'Foto berikutnya',
                background: AppColors.inkStrong,
                foreground: Colors.white,
                onPressed: () => _go(_index + 1),
              ),
            ]),
            const SizedBox(height: 4),
            Text(widget.kosName, style: T.s(12, color: const Color(0xFF909090), height: 20)),
            const SizedBox(height: 20),
            Row(children: [
              for (var i = 0; i < photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Semantics(
                    button: true,
                    selected: i == _index,
                    label: 'Tampilkan ${photos[i].label}',
                    excludeSemantics: true,
                    onTap: () => _go(i),
                    child: GestureDetector(
                      onTap: () => _go(i),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: i == _index ? AppColors.secondary : Colors.transparent, width: 2),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(9),
                          child: SizedBox(width: 60, height: 48, child: KosImage(path: photos[i].path)),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 16),
            Text(
                photos[_index].fromOwner
                    ? 'Foto diunggah pengelola kos'
                    : 'Foto ilustrasi kamar kos · Sumber di catatan aset',
                style: T.s(10, color: AppColors.faint, height: 16)),
          ]),
        ),
      ]),
    );
  }
}
