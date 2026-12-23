import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Wadah satu bagian pada Detail Kos: jarak vertikal dan garis pemisah bawah.
class DetailSection extends StatelessWidget {
  const DetailSection({
    super.key,
    required this.children,
    this.border = true,
    this.padding = const EdgeInsets.symmetric(vertical: 24),
  });
  final List<Widget> children;
  final bool border;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(border: border ? const Border(bottom: BorderSide(color: AppColors.borderCard)) : null),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );
}
