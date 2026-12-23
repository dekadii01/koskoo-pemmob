import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../database/app_exception.dart';
import 'common.dart';

/// Memuat data dari repository dan memuat ulang otomatis setiap kali
/// [AppState.version] berubah (setelah mutasi di mana pun). Menangani
/// loading, error + coba lagi, dan akses ditolak.
class DataLoader<Result> extends StatefulWidget {
  const DataLoader({
    super.key,
    required this.load,
    required this.builder,
    this.deps = const [],
    this.deniedBuilder,
    this.loading,
    this.statusFrame,
    this.keepOnDepsChange = false,
  });

  final Future<Result> Function() load;
  final Widget Function(BuildContext context, Result data) builder;

  /// Nilai lain yang memicu muat ulang ketika berubah (mis. filter kos).
  final List<Object?> deps;
  final Widget Function(BuildContext context, DataException error)? deniedBuilder;
  final Widget? loading;

  /// Membungkus tampilan memuat/error bawaan, mis. agar header halaman tetap
  /// ada ketika [builder] mengembalikan seluruh isi halaman.
  final Widget Function(Widget child)? statusFrame;

  /// Pertahankan isi lama saat [deps] berubah agar posisi gulir tidak hilang.
  /// [builder] wajib menandai sendiri bagian yang belum sesuai [deps] baru.
  final bool keepOnDepsChange;

  @override
  State<DataLoader<Result>> createState() => _DataLoaderState<Result>();
}

class _DataLoaderState<Result> extends State<DataLoader<Result>> {
  Future<Result>? _future;
  int _version = -1;
  Result? _last;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final version = AppScope.of(context).version;
    // Tab yang tersembunyi baru memuat ulang ketika dibuka.
    if (_future != null && !TabVisibility.of(context)) return;
    if (version != _version) {
      _version = version;
      _start(retain: true);
    }
  }

  @override
  void didUpdateWidget(covariant DataLoader<Result> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameDeps(oldWidget.deps, widget.deps)) _start(retain: widget.keepOnDepsChange);
  }

  bool _sameDeps(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Memulai pemuatan tanpa setState (dipanggil sebelum build berikutnya).
  void _start({bool retain = false}) {
    if (!retain) _last = null;
    final generation = ++_generation;
    _future = widget.load().then((value) {
      if (generation == _generation) _last = value;
      return value;
    });
  }

  Widget _framed(Widget child) => widget.statusFrame?.call(child) ?? child;

  void _reload() => setState(() => _start(retain: true));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Result>(
      future: _future,
      builder: (context, snapshot) {
        // Diperiksa lebih dulu: FutureBuilder mempertahankan error lama selama
        // pemuatan ulang, sehingga "Coba lagi" tampak tidak bereaksi.
        if (snapshot.connectionState != ConnectionState.done) {
          // Saat memuat ulang, tampilkan data terakhir agar tidak berkedip.
          final last = _last;
          if (last != null) return widget.builder(context, last);
          return _framed(widget.loading ?? const LoadingView());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          if (error is SessionInvalid) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) AppScope.read(context).signOut(notice: error.message);
            });
          }
          if (error is DataException && widget.deniedBuilder != null) {
            return widget.deniedBuilder!(context, error);
          }
          return _framed(ErrorView(
            message: error is DataException ? error.message : 'Data belum dapat dimuat. Coba lagi.',
            onRetry: _reload,
          ));
        }
        return widget.builder(context, snapshot.data as Result);
      },
    );
  }
}

/// Menandai apakah sebuah tab di dalam `IndexedStack` sedang tampil, agar
/// [DataLoader] di tab tersembunyi menunda pemuatan ulang.
class TabVisibility extends InheritedWidget {
  const TabVisibility({super.key, required this.visible, required super.child});
  final bool visible;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabVisibility>()?.visible ?? true;

  @override
  bool updateShouldNotify(TabVisibility oldWidget) => visible != oldWidget.visible;
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.height = 240});
  final double height;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: const Center(
          child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(horizontal: gutter(context), vertical: 12),
        child: EmptyState(
          icon: 'bell',
          title: 'Ada yang belum beres.',
          message: message,
          action: onRetry == null ? null : PillButton(label: 'Coba lagi', onPressed: onRetry),
        ),
      );
}
