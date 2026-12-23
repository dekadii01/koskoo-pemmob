import 'package:flutter/material.dart';

import 'sheet.dart';

/// Menahan tombol kembali dan Batal pada form yang isinya sudah berubah.
///
/// Selama [saving] halaman tidak bisa ditinggalkan. `Navigator.pop` langsung
/// setelah berhasil menyimpan tidak melewati pemeriksaan ini.
class FormGuard extends StatelessWidget {
  const FormGuard({super.key, required this.isDirty, required this.saving, required this.child});
  final bool Function() isDirty;
  final bool saving;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (didPop) return;
          if (saving) {
            showToast('Tunggu sebentar, data sedang disimpan.');
            return;
          }
          final navigator = Navigator.of(context);
          if (isDirty()) {
            final leave = await showConfirmSheet(
              context,
              title: 'Buang isian ini?',
              object: const SheetObjectCard(title: 'Perubahan belum disimpan', subtitle: 'Isian di halaman ini akan hilang.'),
              message: 'Pilih Batal untuk kembali ke form dan menyimpannya.',
              confirmLabel: 'Buang isian',
            );
            if (!leave || !context.mounted) return;
          }
          navigator.pop();
        },
        child: child,
      );
}
