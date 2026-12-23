import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Foto kos unggahan disalin ke direktori dokumen aplikasi (KOS-4), bukan
/// bergantung pada path sementara image_picker, sehingga tetap tampil
/// setelah aplikasi ditutup dan dibuka kembali.
///
/// Database menyimpan nama filenya saja. Folder aplikasi digabungkan saat
/// foto dibaca, jadi foto tetap ditemukan bila lokasi data aplikasi berubah.
/// Path absolut dari versi lama tetap dikenali.
class PhotoStorage {
  PhotoStorage._();

  static const _folder = 'kos_photos';
  static String? _root;

  /// Menyiapkan folder foto; dipanggil Splash sebelum halaman pertama.
  static Future<void> init() async => _dir();

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _folder));
    if (!await dir.exists()) await dir.create(recursive: true);
    _root = dir.path;
    return dir;
  }

  /// Lokasi file untuk nilai `foto_path` dari database.
  static String resolve(String stored) {
    final root = _root;
    if (root == null) return stored;
    final absolute = p.isAbsolute(stored);
    if (absolute && p.basename(p.dirname(stored)) != _folder) return stored;
    return p.join(root, absolute ? p.basename(stored) : stored);
  }

  /// Menyalin file sumber (sudah dikompres oleh image_picker) dan
  /// mengembalikan nama filenya untuk disimpan di database.
  static Future<String> save(String sourcePath) async {
    final dir = await _dir();
    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = const {'.jpg', '.jpeg', '.png', '.webp'}.contains(ext) ? ext : '.jpg';
    final name = 'kos_${DateTime.now().microsecondsSinceEpoch}$safeExt';
    await File(sourcePath).copy(p.join(dir.path, name));
    return name;
  }

  /// Menghapus file hanya bila berada di folder milik aplikasi.
  static Future<void> deleteIfOwned(String? stored) async {
    if (stored == null || stored.startsWith('asset:')) return;
    try {
      final dir = await _dir();
      final path = resolve(stored);
      if (!p.isWithin(dir.path, path)) return;
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Pembersihan file bersifat best-effort; data DB tetap konsisten.
    }
  }
}
