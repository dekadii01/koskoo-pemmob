import 'package:shared_preferences/shared_preferences.dart';

/// Menyimpan identitas sesi saja (ID user) di shared_preferences (AUTH-5).
/// Role dan status selalu dibaca ulang dari SQLite saat sesi dipulihkan.
class SessionStore {
  SessionStore._();

  static const _key = 'temukos.session.user_id';

  static Future<int?> read() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_key);
  }

  static Future<void> write(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(_key, userId)) throw StateError('Sesi tidak tersimpan.');
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.remove(_key)) throw StateError('Sesi tidak terhapus.');
  }
}
