import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/theme.dart';
import '../../database/app_exception.dart';
import '../../database/db_helper.dart';
import '../../models/user.dart';
import '../../utils/validators.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/sheet.dart';
import 'auth_layout.dart';

/// Registrasi pencari/pemilik (AUTH-1..4). Super Admin hanya dari seed.
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});
  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _role = Role.pencari;
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _busy = true);
    try {
      final user = await AppDatabase.instance.users.register(
        nama: _name.text,
        email: _email.text,
        password: _password.text,
        role: _role,
      );
      if (!mounted) return;
      final stored = await AppScope.read(context).signIn(user);
      if (!stored) showToast('Kamu sudah masuk, tetapi sesi tidak tersimpan. Masuk lagi saat aplikasi dibuka kembali.');
    } on DataException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Pendaftaran belum berhasil. Coba lagi.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      title: 'Buat akun.',
      subtitle: 'Mulai cerita baru.',
      showPhoto: false,
      onBack: () => Navigator.of(context).maybePop(),
      child: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_error != null) ...[AuthNotice(message: _error!), const SizedBox(height: 16)],
            const FieldLabel('Daftar sebagai'),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _RoleCard(
                    icon: 'search',
                    title: 'Pencari kos',
                    text: 'Cari, simpan, dan ulas kos.',
                    selected: _role == Role.pencari,
                    onTap: () => setState(() => _role = Role.pencari),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleCard(
                    icon: 'house',
                    title: 'Pemilik kos',
                    text: 'Catat kamar, penghuni, sewa.',
                    selected: _role == Role.pemilik,
                    onTap: () => setState(() => _role = Role.pemilik),
                  ),
                ),
              ],
            ),
            if (_role == Role.pemilik) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: AppColors.muted, borderRadius: BorderRadius.circular(20)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const AppIcon('shield', size: 18, color: AppColors.inkMuted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Akun pemilik dapat langsung masuk dan mencatat kos. Kos baru tampil di pencarian setelah akun disetujui Super Admin.',
                      style: T.s(12, color: AppColors.inkMuted, height: 20),
                    ),
                  ),
                ]),
              ),
            ],
            const SizedBox(height: 24),
            AppTextField(
              controller: _name,
              label: 'Nama lengkap',
              hint: 'Nama kamu',
              maxLength: 80,
              autofillHints: const [AutofillHints.name],
              validator: V.name,
            ),
            const SizedBox(height: 20),
            AppTextField(
              controller: _email,
              label: 'Email',
              hint: 'nama@email.com',
              keyboardType: TextInputType.emailAddress,
              maxLength: 120,
              autofillHints: const [AutofillHints.email],
              validator: V.email,
            ),
            const SizedBox(height: 20),
            AppTextField(
              controller: _password,
              label: 'Password',
              hint: 'Minimal 6 karakter',
              obscure: _obscure,
              maxLength: 64,
              autofillHints: const [AutofillHints.newPassword],
              validator: V.password,
              suffix: IconButton(
                tooltip: _obscure ? 'Tampilkan password' : 'Sembunyikan password',
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: AppIcon(_obscure ? 'eye' : 'eye-off', size: 20, color: AppColors.inkMuted),
              ),
            ),
            const SizedBox(height: 20),
            AppTextField(
              controller: _confirm,
              label: 'Ulangi password',
              hint: 'Tulis ulang password',
              obscure: _obscure,
              maxLength: 64,
              textInputAction: TextInputAction.done,
              onSubmitted: _submit,
              validator: (value) => (value ?? '') != _password.text ? 'Password belum sama.' : null,
            ),
            const SizedBox(height: 12),
            Text('Password disimpan dalam bentuk hash di perangkat ini.', style: T.s(11, color: AppColors.subtle, height: 20)),
            const SizedBox(height: 24),
            PillButton(label: 'Daftar', expand: true, loading: _busy, onPressed: _busy ? null : _submit),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text('Sudah punya akun?', style: T.s(12, color: AppColors.inkMuted)),
                TextLink(
                  label: 'Masuk',
                  size: 12,
                  color: AppColors.inkStrong,
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.icon, required this.title, required this.text, required this.selected, required this.onTap});
  final String icon;
  final String title;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppColors.inkStrong;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.inkStrong : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: BorderSide(color: selected ? AppColors.inkStrong : AppColors.border),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIcon(icon, size: 20, color: fg),
                const SizedBox(height: 10),
                Text(title, style: T.s(13, weight: T.w600, color: fg)),
                const SizedBox(height: 2),
                Text(text,
                    style: T.s(11, color: selected ? Colors.white.withValues(alpha: .65) : AppColors.subtle, height: 16)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
