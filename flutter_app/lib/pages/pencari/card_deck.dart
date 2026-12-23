import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../app/theme.dart';
import '../../models/kos.dart';
import '../../utils/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/kos_cards.dart';
import '../../widgets/kos_image.dart';

/// Stack kartu Beranda (CRI-10): ketuk kartu → kos berikutnya, panah →
/// detail, hati → favorit. Kartu depan mengikuti jari saat digeser dan keluar
/// ke kiri atau kanan sesuai arah geseran (revisi pengguna); geseran pendek
/// kembali ke tengah dengan pegas. Kartu belakang (naik 18/34 px, skala
/// .94/.88) maju bertahap mengikuti jarak geser. Menghormati reduced motion.
class CardDeck extends StatefulWidget {
  const CardDeck({
    super.key,
    required this.listings,
    required this.favorites,
    required this.onOpen,
    required this.onFavorite,
  });

  final List<KosListing> listings;
  final Set<int> favorites;
  final ValueChanged<int> onOpen;
  final ValueChanged<int> onFavorite;

  @override
  State<CardDeck> createState() => CardDeckState();
}

class CardDeckState extends State<CardDeck> with TickerProviderStateMixin {
  // Posisi lapisan belakang (design.md): naik 18/34 px, skala .94/.88.
  static const _dy = [0.0, -18.0, -34.0];
  static const _scale = [1.0, .94, .88];

  /// Di atas jumlah ini titik indikator (20 px per kos) tidak muat di layar
  /// kecil, sehingga diganti teks "3 dari 18".
  static const _maxDots = 6;

  /// Posisi horizontal kartu depan dalam piksel. Mengikuti jari saat digeser,
  /// lalu dianimasikan (keluar ke kiri/kanan atau pegas kembali ke tengah).
  late final AnimationController _drag = AnimationController.unbounded(vsync: this);

  /// Fade-in kartu yang didaur ulang ke tumpukan belakang.
  late final AnimationController _enter =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 320), value: 1);

  List<int> _order = [];
  bool _exiting = false;
  int? _recycled;
  double _width = 1;

  @override
  void initState() {
    super.initState();
    _order = widget.listings.map((l) => l.kos.id).toList();
  }

  @override
  void dispose() {
    _drag.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant CardDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Parent dapat rebuild kapan saja (mis. favorit disimpan). Urutan hanya
    // disesuaikan bila himpunan kos berubah; animasi berjalan tidak dibatalkan.
    _order = _reconcile(_order);
  }

  List<int> _reconcile(List<int> order) {
    final ids = widget.listings.map((l) => l.kos.id).toList();
    final kept = order.where(ids.contains).toList();
    for (final id in ids) {
      if (!kept.contains(id)) kept.add(id);
    }
    return kept;
  }

  KosListing? _byId(int id) {
    for (final l in widget.listings) {
      if (l.kos.id == id) return l;
    }
    return null;
  }

  bool get _canMove => !_exiting && _order.length > 1;

  /// 0 → kartu depan di tengah; 1 → sudah cukup jauh sehingga kartu
  /// belakang maju penuh satu posisi.
  double get _progress => (_drag.value.abs() / (_width * .6)).clamp(0.0, 1.0).toDouble();

  /// Membawa kos tertentu ke depan (sheet lokasi & titik indikator).
  Future<void> bringToFront(int kosId) => _exit(-1, target: kosId);

  void _onDragStart(DragStartDetails _) {
    if (_canMove) _drag.stop();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    if (_canMove) _drag.value += d.delta.dx;
  }

  void _onDragEnd(DragEndDetails d) {
    if (!_canMove) return;
    final velocity = d.primaryVelocity ?? 0;
    final x = _drag.value;
    final flung = velocity.abs() > 700 && (x == 0 || velocity.sign == x.sign);
    if (x.abs() > _width * .28 || flung) {
      final dir = x.abs() > 8 ? x.sign : (velocity.sign == 0 ? -1.0 : velocity.sign);
      _exit(dir, velocity: velocity);
    } else {
      _settleBack(velocity);
    }
  }

  void _onDragCancel() {
    if (_canMove) _settleBack(0);
  }

  /// Pegas kembali ke tengah bila geseran belum cukup jauh.
  void _settleBack(double velocity) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _drag.value = 0;
      return;
    }
    _drag.animateWith(SpringSimulation(
      const SpringDescription(mass: 1, stiffness: 420, damping: 32),
      _drag.value,
      0,
      velocity,
    ));
  }

  /// Kartu depan keluar ke arah [dir] (-1 kiri, 1 kanan), lalu didaur ulang
  /// ke belakang. Ketukan kartu/titik memakai arah kiri seperti prototipe.
  Future<void> _exit(double dir, {double velocity = 0, int? target}) async {
    if (!_canMove) return;
    if (target != null) {
      if (target == _order.first || !_order.contains(target)) return;
      // Kos tujuan langsung disiapkan tepat di belakang kartu depan.
      setState(() => _order = [_order.first, target, ..._order.skip(1).where((id) => id != target)]);
    }
    _exiting = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!reduce) {
      final end = dir * _width * 1.35;
      final remaining = (end - _drag.value).abs();
      final speed = velocity.abs() > 700 ? velocity.abs() : 1700.0; // px/detik
      final ms = (remaining / speed * 1000).clamp(200.0, 420.0).round();
      await _drag.animateTo(end, duration: Duration(milliseconds: ms), curve: Curves.easeOutCubic);
    }
    if (!mounted) return;
    final previous = _order.first;
    setState(() {
      _order = [..._order.skip(1), previous];
      _recycled = previous;
      _exiting = false;
    });
    _drag.value = 0;
    if (reduce) {
      _enter.value = 1;
    } else {
      _enter.forward(from: 0);
    }
  }

  static double _at(List<double> values, double pos) {
    if (pos <= 0) return values.first;
    if (pos >= values.length - 1) return values.last;
    final i = pos.floor();
    return values[i] + (values[i + 1] - values[i]) * (pos - i);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.listings.isEmpty) {
      return AspectRatio(
        aspectRatio: .842,
        child: Container(
          decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(30)),
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const AppIcon('house', size: 32, color: AppColors.subtle),
            const SizedBox(height: 16),
            Text('Belum ada kos tersedia.', textAlign: TextAlign.center, style: T.s(23, weight: T.w500, height: 32)),
            const SizedBox(height: 12),
            Text('Pilihan kos dengan kamar kosong akan muncul di sini.', textAlign: TextAlign.center, style: T.body()),
          ]),
        ),
      );
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    final front = _byId(_order.first);
    // Hanya 4 kartu teratas yang dibangun (depan, 2 lapis belakang, dan satu
    // yang muncul perlahan). Instance kartu dibuat sekali per build sehingga
    // frame animasi hanya mengubah transform, tidak membangun ulang kartu.
    final visible = _order.take(4).toList();
    final cards = <int, Widget>{};
    for (final id in visible) {
      final listing = _byId(id);
      if (listing == null) continue;
      cards[id] = RepaintBoundary(
        child: _DeckCard(
          listing: listing,
          saved: widget.favorites.contains(id),
          onNext: () => _exit(-1),
          onOpen: () => widget.onOpen(id),
          onFavorite: () => widget.onFavorite(id),
        ),
      );
    }
    return Column(
      children: [
        AspectRatio(
          aspectRatio: .842,
          child: LayoutBuilder(builder: (context, box) {
            _width = box.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _onDragStart,
              onHorizontalDragUpdate: _onDragUpdate,
              onHorizontalDragEnd: _onDragEnd,
              onHorizontalDragCancel: _onDragCancel,
              child: AnimatedBuilder(
                animation: Listenable.merge([_drag, _enter]),
                builder: (context, _) {
                  final p = _progress;
                  final x = _drag.value;
                  return Stack(
                    clipBehavior: Clip.none,
                    children: [
                      for (var i = visible.length - 1; i >= 0; i--)
                        if (cards.containsKey(visible[i])) _layer(visible[i], i, cards[visible[i]]!, p, x),
                    ],
                  );
                },
              ),
            );
          }),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Text('Ketuk atau geser kartu untuk lihat kos berikutnya',
                    style: T.s(10, weight: T.w500, color: AppColors.subtle2, height: 16)),
              ),
              if (widget.listings.length > _maxDots)
                ExcludeSemantics(
                  child: Text(
                    '${widget.listings.indexWhere((l) => l.kos.id == _order.first) + 1} dari ${widget.listings.length}',
                    style: T.s(11, weight: T.w500, color: AppColors.inkMuted, height: 20),
                  ),
                )
              else
                for (final l in widget.listings)
                Semantics(
                  button: true,
                  selected: l.kos.id == _order.first,
                  label: 'Tampilkan ${l.kos.nama}',
                  excludeSemantics: true,
                  onTap: () => bringToFront(l.kos.id),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => bringToFront(l.kos.id),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: Center(
                        child: AnimatedContainer(
                          duration: reduce ? Duration.zero : const Duration(milliseconds: 300),
                          width: l.kos.id == _order.first ? 12 : 4,
                          height: 4,
                          decoration: BoxDecoration(
                            color: l.kos.id == _order.first ? AppColors.inkStrong : const Color(0xFFD9D9D9),
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (front != null)
          Semantics(
            liveRegion: true,
            label: '${front.kos.nama}, ${front.minPrice == null ? '' : Fmt.rupiah(front.minPrice!)} per bulan. '
                '${widget.listings.indexWhere((l) => l.kos.id == front.kos.id) + 1} dari ${widget.listings.length}.',
            child: const SizedBox.shrink(),
          ),
      ],
    );
  }

  /// Satu lapisan kartu. Struktur widget sama untuk semua posisi agar kartu
  /// yang maju ke depan tidak dibuat ulang (tidak berkedip).
  Widget _layer(int id, int index, Widget card, double progress, double x) {
    final isFront = index == 0;
    // Posisi kontinu: kartu belakang maju sebanding jarak geser kartu depan.
    final double pos = isFront ? 0.0 : (index - progress).clamp(0.0, 3.0).toDouble();
    final dy = _at(_dy, pos);
    final scale = _at(_scale, pos);
    var opacity = pos <= 2 ? 1.0 : (3 - pos).clamp(0.0, 1.0).toDouble();
    if (id == _recycled) opacity *= _enter.value;
    final dx = isFront ? x : 0.0;
    // Rotasi ringan searah geseran, berporos di bawah kartu.
    final angle = isFront ? (x / _width) * .14 : 0.0;
    return Positioned.fill(
      key: ValueKey<int>(id),
      child: IgnorePointer(
        ignoring: !isFront || _exiting,
        child: ExcludeSemantics(
          excluding: !isFront,
          child: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(dx, dy),
              child: Transform.rotate(
                angle: angle,
                alignment: Alignment.bottomCenter,
                child: Transform.scale(scale: scale, alignment: Alignment.topCenter, child: card),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DeckCard extends StatelessWidget {
  const _DeckCard({required this.listing, required this.saved, required this.onNext, required this.onOpen, required this.onFavorite});
  final KosListing listing;
  final bool saved;
  final VoidCallback onNext;
  final VoidCallback onOpen;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    final kos = listing.kos;
    final rating = listing.ratingAvg;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFE3E3E3),
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 28, offset: Offset(0, 22), spreadRadius: -20)],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          KosImage(path: kos.fotoPath, semanticLabel: 'Foto ${kos.nama}'),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0xE6171717), Color(0x00000000)],
                  stops: [0, .55],
                ),
              ),
            ),
          ),
          Semantics(
            button: true,
            label: '${kos.nama}. Lihat kos berikutnya',
            child: Material(color: Colors.transparent, child: InkWell(onTap: onNext)),
          ),
          Positioned(top: 16, right: 16, child: HeartButton(saved: saved, onPressed: onFavorite, name: kos.nama, onPhoto: true, iconSize: 24)),
          Positioned(
            left: 20,
            right: 20,
            bottom: 24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IgnorePointer(
                  child: Row(children: [
                    if (rating == null)
                      Text('Belum ada ulasan', style: T.s(11, color: Colors.white.withValues(alpha: .9), height: 20))
                    else ...[
                      AppIcon('star', size: 12, color: Colors.white.withValues(alpha: .9), filled: true),
                      const SizedBox(width: 6),
                      Text(Fmt.ratingShort(rating), style: T.s(11, color: Colors.white.withValues(alpha: .9), height: 20)),
                    ],
                    Text('  ·  ', style: T.s(11, color: Colors.white.withValues(alpha: .6))),
                    Text('${listing.emptyRooms.length} kamar kosong',
                        style: T.s(11, color: Colors.white.withValues(alpha: .9), height: 20)),
                  ]),
                ),
                const SizedBox(height: 8),
                IgnorePointer(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Text(kos.cardTitle, style: T.s(29, weight: T.w600, color: Colors.white, height: 31, spacing: -.9)),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: IgnorePointer(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(
                              text: listing.minPrice == null ? 'Penuh' : Fmt.rupiah(listing.minPrice!),
                              style: T.s(16, weight: T.w500, color: Colors.white, height: 24)),
                          TextSpan(text: '/bulan', style: T.s(9, color: Colors.white.withValues(alpha: .85))),
                        ])),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Lihat detail ${kos.nama}',
                      excludeSemantics: true,
                      onTap: onOpen,
                      child: Material(
                        color: Colors.white.withValues(alpha: .1),
                        shape: CircleBorder(side: BorderSide(color: Colors.white.withValues(alpha: .35))),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onOpen,
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Center(child: AppIcon('arrow', size: 19, color: Colors.white)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
