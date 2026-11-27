import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../database/app_exception.dart';
import '../database/db_helper.dart';
import '../pages/auth/login_page.dart';
import '../pages/auth/register_page.dart';
import 'common.dart';
import 'sheet.dart';

/// Meminta tamu masuk sebelum aksi akun (favorit, ulasan) — AUTH-10.
Future<void> promptLogin(BuildContext context, {required String message}) async {
  await showAppSheet<void>(
    context,
    title: 'Masuk dulu, yuk',
    builder: (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(message, style: T.s(13, color: AppColors.inkMuted, height: 24)),
        const SizedBox(height: 24),
        PillButton(
          label: 'Masuk',
          expand: true,
          onPressed: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginPage(pushed: true)));
          },
        ),
        const SizedBox(height: 12),
        PillButton(
          label: 'Buat akun baru',
          variant: PillVariant.secondary,
          expand: true,
          onPressed: () {
            Navigator.of(ctx).pop();
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterPage()));
          },
        ),
      ],
    ),
  );
}

/// Menambah/menghapus favorit untuk akun pencari (CRI-6).
Future<void> toggleFavorite(BuildContext context, int kosId) async {
  final state = AppScope.read(context);
  final user = state.user;
  if (user == null) {
    await promptLogin(context, message: 'Masuk ke akun pencari untuk menyimpan kos favorit dan melihatnya lagi nanti.');
    return;
  }
  if (!user.isPencari) {
    showToast('Favorit tersedia untuk akun pencari kos.');
    return;
  }
  await runAction(context, () async {
    final saved = await AppDatabase.instance.favorit.toggle(user.id, kosId);
    state.bump();
    showToast(saved ? 'Kos ditambahkan ke simpanan' : 'Kos dihapus dari simpanan');
  });
}

/// Menjalankan aksi data dengan penanganan error seragam (toast) dan
/// invalidasi sesi bila akun tidak lagi valid. Mengembalikan true bila sukses.
Future<bool> runAction(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on SessionInvalid catch (e) {
    if (context.mounted) await AppScope.read(context).signOut(notice: e.message);
    showToast(e.message);
  } on DataException catch (e) {
    showToast(e.message);
  } catch (_) {
    showToast('Terjadi kesalahan. Coba lagi.');
  }
  return false;
}

/// Membuka URL eksternal (WhatsApp/Google Maps) dengan pesan bila gagal.
Future<void> openExternal(String url, {String failMessage = 'Aplikasi tujuan tidak dapat dibuka.'}) async {
  try {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok) showToast(failMessage);
  } catch (_) {
    showToast(failMessage);
  }
}

/// Nomor WhatsApp internasional dari nomor lokal (`08…` → `628…`).
String waNumber(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.startsWith('0')) digits = '62${digits.substring(1)}';
  return digits;
}

String waUrl(String number, String message) =>
    'https://wa.me/${waNumber(number)}?text=${Uri.encodeComponent(message)}';

String mapsUrl(double lat, double lng) =>
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$lat,$lng')}';
