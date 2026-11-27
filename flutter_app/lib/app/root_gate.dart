import 'package:flutter/material.dart';

import '../models/user.dart';
import '../pages/admin/admin_shell.dart';
import '../pages/auth/login_page.dart';
import '../pages/pemilik/pemilik_shell.dart';
import '../pages/pencari/pencari_shell.dart';
import 'app_state.dart';

/// Memilih shell sesuai sesi: Login, tamu/pencari, pemilik, atau admin.
/// Shell diberi key per user agar state lama tidak terbawa antar akun.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final user = state.user;
    if (user == null) {
      return state.isGuest ? const PencariShell(key: ValueKey('guest')) : const LoginPage();
    }
    return switch (user.role) {
      Role.admin => AdminShell(key: ValueKey('admin-${user.id}')),
      Role.pemilik => PemilikShell(key: ValueKey('pemilik-${user.id}')),
      _ => PencariShell(key: ValueKey('pencari-${user.id}')),
    };
  }
}
