import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Isian Form Kos yang dititipkan sementara saat kamera/galeri terbuka.
/// Android dapat menghentikan aplikasi pada saat itu; tanpa titipan ini
/// seluruh isian hilang. Dihapus begitu pemilih foto kembali dengan normal.
class KosDraft {
  KosDraft._();

  static const _key = 'temukos.draft.kos';

  static Future<void> save(int userId, int? kosId, Map<String, String?> fields) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode({'user': userId, 'kos': kosId, 'isi': fields}));
  }

  static Future<void> clear() async => (await SharedPreferences.getInstance()).remove(_key);

  /// Mengambil lalu menghapus titipan; null bila bukan milik form ini.
  static Future<Map<String, String?>?> take(int userId, int? kosId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (data['user'] != userId || data['kos'] != kosId) return null;
      await prefs.remove(_key);
      return (data['isi'] as Map<String, dynamic>).cast<String, String?>();
    } catch (_) {
      await prefs.remove(_key);
      return null;
    }
  }
}
