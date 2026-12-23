import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/root_gate.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../utils/photo_storage.dart';
import '../../widgets/common.dart';

/// Splash Koswata (AUTH-9) dengan animasi pembuka bertahap.
///
/// Inisialisasi DB/seed dan pemeriksaan sesi berjalan bersamaan dengan
/// animasi. Urutan intro (±1,6 detik, permintaan pengguna):
/// 1. lingkaran hitam muncul dengan pantulan halus,
/// 2. garis rumah digambar di dalamnya,
/// 3. huruf "Koswata" naik satu per satu,
/// 4. tagline muncul.
/// Setelah intro selesai **dan** DB siap, semua elemen membesar sedikit sambil
/// memudar, lalu halaman berikutnya muncul dengan fade. Reduced motion
/// melewati seluruh animasi. Error inisialisasi tetap menampilkan Coba lagi.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  static const _name = 'Koswata';

  late final AnimationController _intro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _outro =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  bool _ready = false;
  bool _leaving = false;
  bool _slow = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((status) {
      if (status == AnimationStatus.completed) _maybeFinish();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (MediaQuery.disableAnimationsOf(context)) {
        _intro.value = 1;
      } else {
        _intro.forward();
      }
      _init();
    });
  }

  @override
  void dispose() {
    _intro.dispose();
    _outro.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    setState(() {
      _error = null;
      _slow = false;
    });
    // Indikator kecil hanya bila inisialisasi lebih lama dari intro.
    Future<void>.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && !_ready && _error == null) setState(() => _slow = true);
    });
    try {
      await AppDatabase.open();
      try {
        await PhotoStorage.init();
      } catch (_) {
        // Foto unggahan memakai gambar pengganti; aplikasi tetap bisa dibuka.
      }
      if (!mounted) return;
      await AppScope.read(context).restoreSession();
      if (!mounted) return;
      _ready = true;
      _maybeFinish();
    } on DatabaseTooNew catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error =
          'Database aplikasi belum dapat disiapkan. Pastikan penyimpanan perangkat cukup, lalu coba lagi.');
    }
  }

  Future<void> _maybeFinish() async {
    if (!_ready || _leaving || _intro.value < 1 || !mounted) return;
    _leaving = true;
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (!reduce) await _outro.forward();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(PageRouteBuilder(
      transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => const RootGate(),
      transitionsBuilder: (_, animation, _, child) {
        final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 1.03, end: 1.0).animate(curved), child: child),
        );
      },
    ));
  }

  /// Nilai 0–1 untuk sub-rentang [start, end] dari intro.
  double _phase(double start, double end, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_intro.value - start) / (end - start)).clamp(0.0, 1.0).toDouble());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: AnimatedBuilder(
          animation: Listenable.merge([_intro, _outro]),
          builder: (context, _) {
            final out = Curves.easeInCubic.transform(_outro.value);
            final mark = _phase(0, .32, Curves.easeOutBack);
            final markFade = _phase(0, .18);
            final house = _phase(.16, .56, Curves.easeInOutCubic);
            final tagline = _phase(.72, 1);
            return Opacity(
              opacity: 1 - out,
              child: Transform.scale(
                scale: 1 + .12 * out,
                child: _scrollable(Padding(
                  padding: EdgeInsets.symmetric(horizontal: gutter(context)),
                  // Selebar layar; tanpa ini kolom menyusut dan menempel ke kiri.
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (_error == null) const Spacer(flex: 3) else const SizedBox.shrink(),
                        Column(mainAxisSize: MainAxisSize.min, children: [
                          Semantics(
                            label: 'Koswata',
                            child: Opacity(
                              opacity: markFade,
                              child: Transform.scale(
                                scale: .55 + .45 * mark,
                                child: Container(
                                  width: 88,
                                  height: 88,
                                  decoration: const BoxDecoration(color: AppColors.inkStrong, shape: BoxShape.circle),
                                  child: CustomPaint(painter: _HousePainter(house)),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 24),
                          ExcludeSemantics(child: _wordmark()),
                          const SizedBox(height: 6),
                          Opacity(
                            opacity: tagline,
                            child: Transform.translate(
                              offset: Offset(0, 8 * (1 - tagline)),
                              child: Text('Tempat pulang. Awal cerita.',
                                  style: T.s(13, color: AppColors.inkMuted, height: 20)),
                            ),
                          ),
                          const SizedBox(height: 32),
                          SizedBox(
                            height: 3,
                            width: 56,
                            child: AnimatedOpacity(
                              opacity: _slow && _error == null ? 1 : 0,
                              duration: const Duration(milliseconds: 250),
                              child: Semantics(
                                label: 'Menyiapkan aplikasi',
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(99),
                                  child: const LinearProgressIndicator(
                                    minHeight: 3,
                                    backgroundColor: AppColors.soft,
                                    color: AppColors.inkStrong,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 16),
                            EmptyState(
                              icon: 'bell',
                              title: 'Belum bisa dibuka.',
                              message: _error!,
                              action: PillButton(label: 'Coba lagi', onPressed: _init),
                            ),
                            const SizedBox(height: 16),
                          ],
                        ]),
                        if (_error == null) const Spacer(flex: 4),
                        Opacity(
                          opacity: tagline,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Text('Kos Bali · Data tersimpan di perangkat',
                                textAlign: TextAlign.center,
                                style: T.s(10, color: AppColors.faint, height: 16)),
                          ),
                        ),
                      ],
                    ),
                  ),
                )),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Pesan gagal bisa lebih tinggi dari layar (teks besar, lanskap), jadi
  /// halaman dapat digulir selama pesan itu tampil. `Spacer` tidak dipakai saat
  /// itu karena tinggi di dalam gulungan tidak berbatas.
  Widget _scrollable(Widget child) => _error == null
      ? child
      : LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: child,
            ),
          ),
        );

  /// Huruf "Koswata" naik dan muncul satu per satu (jeda 50 ms per huruf).
  Widget _wordmark() {
    final style = T.s(32, weight: T.w600, height: 40, spacing: -1.2);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _name.length; i++)
          Builder(builder: (_) {
            final t = _phase(.38 + i * .05, .68 + i * .05);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - t)),
                child: Text(_name[i], style: style),
              ),
            );
          }),
      ],
    );
  }
}

/// Menggambar garis rumah (ikon `house`) secara bertahap sesuai [progress].
class _HousePainter extends CustomPainter {
  const _HousePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    const icon = 40.0;
    final s = icon / 24;
    final ox = (size.width - icon) / 2;
    final oy = (size.height - icon) / 2;
    Offset p(double x, double y) => Offset(ox + x * s, oy + y * s);
    final path = Path()
      ..moveTo(p(3, 10).dx, p(3, 10).dy)
      ..lineTo(p(12, 3).dx, p(12, 3).dy)
      ..lineTo(p(21, 10).dx, p(21, 10).dy)
      ..lineTo(p(21, 21).dx, p(21, 21).dy)
      ..lineTo(p(15, 21).dx, p(15, 21).dy)
      ..lineTo(p(15, 14).dx, p(15, 14).dy)
      ..lineTo(p(9, 14).dx, p(9, 14).dy)
      ..lineTo(p(9, 21).dx, p(9, 21).dy)
      ..lineTo(p(3, 21).dx, p(3, 21).dy)
      ..close();
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (progress >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (sum, m) => sum + m.length);
    var remaining = total * progress;
    for (final PathMetric m in metrics) {
      if (remaining <= 0) break;
      final len = remaining < m.length ? remaining : m.length;
      canvas.drawPath(m.extractPath(0, len), paint);
      remaining -= len;
    }
  }

  @override
  bool shouldRepaint(covariant _HousePainter oldDelegate) => oldDelegate.progress != progress;
}
