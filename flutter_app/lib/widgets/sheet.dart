import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import 'app_icon.dart';
import 'common.dart';

/// Toast pil `#262626`, teks putih 13 px, ~2,6 detik (design.md bagian 7).
void showToast(String message) {
  final messenger = rootMessengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: Colors.transparent,
        elevation: 0,
        duration: const Duration(milliseconds: 2600),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 96),
        padding: EdgeInsets.zero,
        content: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.toast,
              borderRadius: BorderRadius.circular(99),
              boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))],
            ),
            child: Text(message, textAlign: TextAlign.center, style: T.s(13, color: Colors.white, height: 20)),
          ),
        ),
      ),
    );
}

/// Bottom sheet beradius besar pengganti modal generik (design.md "Dialog").
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.card,
    barrierColor: const Color(0x661A1A1A),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    clipBehavior: Clip.antiAlias,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .9),
    builder: (sheetContext) => AppSheet(title: title, child: builder(sheetContext)),
  );
}

class AppSheet extends StatelessWidget {
  const AppSheet({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 20),
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: const Color(0xFFD9D9D9), borderRadius: BorderRadius.circular(99)),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const AppIcon('spark', size: 14, color: Color(0xFF909090), strokeWidth: 1.2),
                          const SizedBox(width: 6),
                          Text('TEMU KOS',
                              style: T.s(10, weight: T.w500, color: const Color(0xFF909090), spacing: 2, height: 16)),
                        ]),
                        const SizedBox(height: 8),
                        Semantics(
                          header: true,
                          child: Text(title, style: T.s(26, weight: T.w500, height: 31, spacing: -.9)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  CircleIconButton(
                    icon: 'close',
                    size: 40,
                    iconSize: 16,
                    label: 'Tutup',
                    background: Colors.white,
                    border: const Color(0xFFE9E9E9),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottom > 28 ? bottom : 28),
              child: DefaultTextStyle.merge(style: T.s(14, color: AppColors.inkMuted, height: 24), child: child),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kotak objek yang akan diubah (dipakai pada konfirmasi).
class SheetObjectCard extends StatelessWidget {
  const SheetObjectCard({super.key, required this.title, this.subtitle, this.extra, this.icon});
  final String title;
  final String? subtitle;
  final Widget? extra;
  final String? icon;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(23)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon != null) ...[IconTile(icon: icon!, size: 48, radius: 16, iconSize: 24), const SizedBox(height: 16)],
            Text(title, style: T.s(18, weight: T.w500, height: 28)),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(subtitle!, style: T.s(12, color: AppColors.inkMuted, height: 24)),
            ],
            ?extra,
          ],
        ),
      );
}

/// Konfirmasi standar: objek, dampak tindakan, Batal (fokus awal), satu
/// tombol konfirmasi. Mengembalikan true bila dikonfirmasi.
Future<bool> showConfirmSheet(
  BuildContext context, {
  required String title,
  required Widget object,
  required String message,
  required String confirmLabel,
  Widget? extra,
}) async {
  final result = await showAppSheet<bool>(
    context,
    title: title,
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        object,
        const SizedBox(height: 16),
        Text(message, style: T.s(13, color: AppColors.inkMuted, height: 24)),
        ?extra,
        const SizedBox(height: 24),
        Row(children: [
          Expanded(
            child: PillButton(
              label: 'Batal',
              variant: PillVariant.secondary,
              expand: true,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: PillButton(label: confirmLabel, expand: true, onPressed: () => Navigator.of(ctx).pop(true)),
          ),
        ]),
      ],
    ),
  );
  return result ?? false;
}
