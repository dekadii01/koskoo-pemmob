import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/root_gate.dart';
import '../../app/theme.dart';
import '../../database/db_helper.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';

/// Splash: inisialisasi DB + seed sekali, lalu periksa sesi (AUTH-9).
/// Tidak ada timer dekoratif; error menampilkan pesan dan Coba lagi.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  String? _error;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppDatabase.open();
      if (!mounted) return;
      await AppScope.read(context).restoreSession();
      if (!mounted) return;
      final reduce = MediaQuery.disableAnimationsOf(context);
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 250),
        pageBuilder: (_, _, _) => const RootGate(),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Database aplikasi belum dapat disiapkan. Pastikan penyimpanan perangkat cukup, lalu coba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter(context)),
          child: Column(
            children: [
              const Spacer(flex: 3),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.muted,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.soft2),
                ),
                child: const Center(child: AppIcon('house', size: 30, color: AppColors.inkStrong)),
              ),
              const SizedBox(height: 20),
              Text('Temu Kos', style: T.s(28, weight: T.w600, height: 36, spacing: -1)),
              const SizedBox(height: 4),
              Text('Tempat pulang. Awal cerita.', style: T.s(13, color: AppColors.inkMuted, height: 20)),
              const SizedBox(height: 32),
              if (_busy)
                Semantics(
                  label: 'Menyiapkan aplikasi',
                  child: const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (_error != null)
                EmptyState(
                  icon: 'bell',
                  title: 'Belum bisa dibuka.',
                  message: _error!,
                  action: PillButton(label: 'Coba lagi', onPressed: _init),
                ),
              const Spacer(flex: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const AppIcon('spark', size: 14, color: AppColors.subtle2, strokeWidth: 1.2),
                  const SizedBox(width: 6),
                  Text('Kos Bali · Data tersimpan di perangkat', style: T.s(10, color: AppColors.faint, height: 16)),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
