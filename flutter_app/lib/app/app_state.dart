import 'package:flutter/material.dart';

import '../database/db_helper.dart';
import '../models/user.dart';
import '../utils/clock.dart';
import '../utils/session.dart';

/// Kunci global untuk navigasi & toast dari luar konteks halaman.
final rootNavigatorKey = GlobalKey<NavigatorState>();
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// State aplikasi sederhana: sesi user, mode tamu, tab aktif, dan versi data.
///
/// Setiap mutasi memanggil [bump] sehingga semua daftar, detail, dashboard,
/// pencarian, dan admin memuat ulang dari SQLite (satu sumber data).
class AppState extends ChangeNotifier {
  AppUser? _user;
  bool _guest = false;
  int _version = 0;
  String? _notice;
  String _day = Clock.today();

  /// Tab aktif shell (dikontrol juga oleh halaman yang di-push).
  final ValueNotifier<int> tab = ValueNotifier<int>(0);

  AppUser? get user => _user;
  bool get isGuest => _user == null && _guest;
  bool get signedIn => _user != null;
  int get version => _version;

  /// Pesan sekali tampil (mis. sesi berakhir) untuk halaman login.
  String? takeNotice() {
    final value = _notice;
    _notice = null;
    return value;
  }

  /// Memulihkan sesi: baca ID dari preferences, lalu cek user di DB (AUTH-5).
  Future<void> restoreSession() async {
    final int? id;
    try {
      id = await SessionStore.read();
    } catch (_) {
      // Database tetap dapat dipakai; pengguna cukup masuk kembali.
      _notice = 'Sesi sebelumnya tidak dapat dibaca. Silakan masuk kembali.';
      return;
    }
    if (id == null) return;
    final user = await AppDatabase.instance.users.findById(id);
    if (user == null || !user.isActive) {
      await _clearStored();
      _notice = user == null
          ? 'Akun pada sesi sebelumnya sudah tidak tersedia. Silakan masuk kembali.'
          : 'Akunmu sedang dinonaktifkan. Hubungi admin Koswata.';
      return;
    }
    _user = user;
  }

  /// Masuk. Mengembalikan false bila sesi tidak tersimpan di perangkat:
  /// pengguna tetap masuk, tetapi perlu masuk lagi setelah aplikasi ditutup.
  Future<bool> signIn(AppUser user) async {
    var stored = true;
    try {
      await SessionStore.write(user.id);
    } catch (_) {
      stored = false;
    }
    _popToRoot();
    _user = user;
    _guest = false;
    tab.value = 0;
    _version++;
    notifyListeners();
    return stored;
  }

  void continueAsGuest() {
    _popToRoot();
    _guest = true;
    tab.value = 0;
    notifyListeners();
  }

  /// Logout: hapus sesi dan kembali ke Login (AUTH-6).
  Future<void> signOut({String? notice}) async {
    final cleared = await _clearStored();
    _popToRoot();
    _user = null;
    _guest = false;
    _notice = cleared ? notice : _clearFailed;
    tab.value = 0;
    _version++;
    notifyListeners();
  }

  static const _clearFailed = 'Kamu sudah keluar, tetapi sesi lama belum terhapus dari perangkat. '
      'Masuk lalu keluar sekali lagi agar akun tidak terbuka otomatis.';

  Future<bool> _clearStored() async {
    try {
      await SessionStore.clear();
      return true;
    } catch (_) {
      return false;
    }
  }

  void _popToRoot() => rootNavigatorKey.currentState?.popUntil((route) => route.isFirst);

  /// Membaca ulang user dari DB (saat resume atau setelah aksi admin).
  /// Akun terhapus/nonaktif/berganti role keluar dari sesi.
  Future<void> refreshSession() async {
    final current = _user;
    if (current == null || !AppDatabase.isOpen) return;
    final fresh = await AppDatabase.instance.users.findById(current.id);
    // Pengguna bisa logout atau ganti akun selama query berjalan.
    if (!identical(_user, current)) return;
    if (fresh == null || !fresh.isActive || fresh.role != current.role) {
      await signOut(
        notice: fresh == null
            ? 'Akunmu sudah tidak tersedia. Silakan masuk dengan akun lain.'
            : 'Akunmu sedang dinonaktifkan. Hubungi admin Koswata.',
      );
      return;
    }
    // Muat ulang tampilan hanya bila ada yang berubah: data akun atau hari
    // (status tagihan dan ketersediaan bergantung pada tanggal).
    final today = Clock.today();
    if (fresh.sameAs(current) && today == _day) return;
    _day = today;
    _user = fresh;
    _version++;
    notifyListeners();
  }

  /// Menandai data berubah agar semua tampilan memuat ulang.
  void bump() {
    _version++;
    notifyListeners();
  }

  void goTab(int index) {
    rootNavigatorKey.currentState?.popUntil((route) => route.isFirst);
    tab.value = index;
  }
}

/// Penyedia [AppState] ke pohon widget.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  /// Membaca dan berlangganan perubahan state.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Membaca tanpa berlangganan.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
