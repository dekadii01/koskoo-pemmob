import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../utils/validators.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'auth_layout.dart';
import 'register_page.dart';

/// Login (AUTH-6, AUTH-10, AUTH-11): validasi, tampil/sembunyi password,
/// feedback error, tautan registrasi, dan Jelajahi kos dulu.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.pushed = false});

  /// true bila dibuka dari mode tamu (ada tombol kembali).
  final bool pushed;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final notice = AppScope.read(context).takeNotice();
      if (notice != null) setState(() => _notice = notice);
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final user = await AppDatabase.instance.users.login(_email.text, _password.text);
      if (!mounted) return;
      final stored = await AppScope.read(context).signIn(user);
      if (!stored) showToast('Kamu sudah masuk, tetapi sesi tidak tersimpan. Masuk lagi saat aplikasi dibuka kembali.');
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Belum bisa masuk. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Masuk.',
      subtitle: 'Lanjutkan ceritamu.',
      onBack: widget.pushed ? () => Navigator.of(context).maybePop() : null,
      child: Form(
        key: _form,
        child: AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_notice != null) ...[AuthNotice(message: _notice!, icon: 'shield'), const SizedBox(height: 16)],
              if (_error != null) ...[AuthNotice(message: _error!), const SizedBox(height: 16)],
              AppTextField(
                controller: _email,
                label: 'Email',
                hint: 'nama@email.com',
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                maxLength: 120,
                validator: V.email,
              ),
              const SizedBox(height: 20),
              AppTextField(
                controller: _password,
                label: 'Password',
                hint: 'Minimal 6 karakter',
                obscure: _obscure,
                maxLength: 64,
                autofillHints: const [AutofillHints.password],
                textInputAction: TextInputAction.done,
                onSubmitted: _submit,
                validator: V.password,
                suffix: IconButton(
                  tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: AppIcon(_obscure ? 'eye' : 'eye-off', size: 20, color: AppColors.inkMuted),
                ),
              ),
              const SizedBox(height: 28),
              PillButton(label: 'Masuk', expand: true, loading: _busy, onPressed: _busy ? null : _submit),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Belum punya akun?', style: T.s(12, color: AppColors.inkMuted)),
                  TextLink(
                    label: 'Daftar',
                    size: 12,
                    color: AppColors.inkStrong,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterPage())),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Divider(),
              const SizedBox(height: 20),
              PillButton(
                label: 'Jelajahi kos dulu',
                icon: 'search',
                variant: PillVariant.secondary,
                expand: true,
                onPressed: () => AppScope.read(context).continueAsGuest(),
              ),
              const SizedBox(height: 12),
              Text(
                'Tamu dapat melihat Beranda, Cari, dan Detail Kos. Favorit, ulasan, dan data penghuni memerlukan akun.',
                textAlign: TextAlign.center,
                style: T.s(11, color: AppColors.subtle, height: 20),
              ),
              const FootNote('Akun demo tersedia di README proyek.'),
            ],
          ),
        ),
      ),
    );
  }
}
