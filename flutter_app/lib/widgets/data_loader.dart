import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../database/app_exception.dart';
import 'common.dart';

/// Memuat data dari repository dan memuat ulang otomatis setiap kali
/// [AppState.version] berubah (setelah mutasi di mana pun). Menangani
/// loading, error + coba lagi, dan akses ditolak.
class DataLoader<T> extends StatefulWidget {
  const DataLoader({
    super.key,
    required this.load,
    required this.builder,
    this.deps = const [],
    this.deniedBuilder,
    this.loading,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data) builder;

  /// Nilai lain yang memicu muat ulang ketika berubah (mis. filter kos).
  final List<Object?> deps;
  final Widget Function(BuildContext context, DataException error)? deniedBuilder;
  final Widget? loading;

  @override
  State<DataLoader<T>> createState() => _DataLoaderState<T>();
}

class _DataLoaderState<T> extends State<DataLoader<T>> {
  Future<T>? _future;
  int _version = -1;
  T? _last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final version = AppScope.of(context).version;
    if (version != _version) {
      _version = version;
      _start();
    }
  }

  @override
  void didUpdateWidget(covariant DataLoader<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameDeps(oldWidget.deps, widget.deps)) _start();
  }

  bool _sameDeps(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// Memulai pemuatan tanpa setState (dipanggil sebelum build berikutnya).
  void _start() {
    _future = widget.load().then((value) {
      _last = value;
      return value;
    });
  }

  void _reload() => setState(_start);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: _future,
      builder: (context, snapshot) {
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
          return ErrorView(
            message: error is DataException ? error.message : 'Data belum dapat dimuat. Coba lagi.',
            onRetry: _reload,
          );
        }
        if (snapshot.connectionState != ConnectionState.done) {
          // Saat memuat ulang, tampilkan data terakhir agar tidak berkedip.
          final last = _last;
          if (last != null) return widget.builder(context, last);
          return widget.loading ?? const LoadingView();
        }
        return widget.builder(context, snapshot.data as T);
      },
    );
  }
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
