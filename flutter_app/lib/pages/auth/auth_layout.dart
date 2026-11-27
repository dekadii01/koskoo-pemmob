import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/kos_image.dart';

/// Kerangka bersama Login & Registrasi: label Temu Kos, kartu foto kos
/// (mengikuti stack Beranda), judul dua baris hitam/abu seperti header
/// Beranda, lalu form.
class AuthLayout extends StatelessWidget {
  const AuthLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onBack,
    this.showPhoto = true,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onBack;
  final bool showPhoto;

  @override
  Widget build(BuildContext context) {
    final g = gutter(context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(g, 12, g, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (onBack != null) ...[
                    CircleIconButton(icon: 'back', label: 'Kembali', onPressed: onBack),
                    const SizedBox(width: 12),
                  ],
                  const AppIcon('spark', size: 14, color: Color(0xFF909090), strokeWidth: 1.2),
                  const SizedBox(width: 6),
                  Text('TEMU KOS', style: T.s(10, weight: T.w500, color: const Color(0xFF909090), spacing: 2)),
                ],
              ),
              if (showPhoto) ...[
                const SizedBox(height: 20),
                ClipRRect(
                  borderRadius: BorderRadius.circular(30),
                  child: AspectRatio(
                    aspectRatio: 1.55,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        const KosImage(path: 'asset:teduh', semanticLabel: 'Ilustrasi kamar kos'),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [Color(0xE6171717), Color(0x00000000)],
                              stops: [0, .7],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          right: 20,
                          bottom: 20,
                          child: Text('Tempat pulang.\nAwal cerita.',
                              style: T.s(26, weight: T.w600, color: Colors.white, height: 29, spacing: -.9)),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 28),
              Semantics(
                header: true,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: '$title\n', style: T.s(24, weight: T.w600, height: 27, spacing: -.9)),
                    TextSpan(
                        text: subtitle,
                        style: T.s(24, weight: T.w600, height: 27, spacing: -.9, color: AppColors.subtle2)),
                  ]),
                ),
              ),
              const SizedBox(height: 24),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Pesan error/info di atas form auth (kartu abu-abu dengan ikon).
class AuthNotice extends StatelessWidget {
  const AuthNotice({super.key, required this.message, this.icon = 'bell'});
  final String message;
  final String icon;
  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.muted,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFD4D4D4)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppIcon(icon, size: 18, color: AppColors.inkStrong),
              const SizedBox(width: 10),
              Expanded(child: Text(message, style: T.s(12, color: AppColors.ink, height: 20))),
            ],
          ),
        ),
      );
}
