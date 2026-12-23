import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import '../database/app_exception.dart';
import '../database/db_helper.dart';
import '../pages/auth/login_page.dart';
import '../pages/auth/register_page.dart';
import '../utils/photo_storage.dart';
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
/// Di dalam bottom sheet isi [onError], karena toast tertutup oleh sheet.
Future<bool> runAction(BuildContext context, Future<void> Function() action, {ValueChanged<String>? onError}) async {
  final report = onError ?? showToast;
  try {
    await action();
    return true;
  } on SessionInvalid catch (e) {
    if (context.mounted) await AppScope.read(context).signOut(notice: e.message);
    showToast(e.message);
  } on DataException catch (e) {
    report(e.message);
  } catch (_) {
    report('Terjadi kesalahan. Coba lagi.');
  }
  return false;
}

/// Menghapus file foto kos yang tidak lagi dipakai kos mana pun. Kegagalan di
/// sini tidak membatalkan perubahan data yang sudah tersimpan.
Future<void> cleanupKosPhoto(String? photo) async {
  if (photo == null) return;
  try {
    if (await AppDatabase.instance.kos.photoUsage(photo) == 0) await PhotoStorage.deleteIfOwned(photo);
  } catch (_) {
    // File yang tertinggal hanya memakan ruang; data tetap benar.
  }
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

/// Nomor WhatsApp internasional dari nomor Indonesia: `08…`, `8…`, `62…`, dan
/// `62 08…` semuanya menjadi `628…`.
String waNumber(String raw) {
  var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (RegExp(r'^(0|8)').hasMatch(digits)) digits = '62$digits';
  return digits.replaceFirst(RegExp(r'^620+'), '62');
}

String waUrl(String number, String message) =>
    'https://wa.me/${waNumber(number)}?text=${Uri.encodeComponent(message)}';

String mapsUrl(double lat, double lng) =>
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent('$lat,$lng')}';
