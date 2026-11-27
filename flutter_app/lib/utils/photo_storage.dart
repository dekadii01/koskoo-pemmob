import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Foto kos unggahan disalin ke direktori dokumen aplikasi (KOS-4), bukan
/// bergantung pada path sementara image_picker, sehingga tetap tampil
/// setelah aplikasi ditutup dan dibuka kembali.
class PhotoStorage {
  PhotoStorage._();

  static const _folder = 'kos_photos';

  static Future<Directory> _dir() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, _folder));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Menyalin file sumber (sudah dikompres oleh image_picker) dan
  /// mengembalikan path permanen.
  static Future<String> save(String sourcePath) async {
    final dir = await _dir();
    final ext = p.extension(sourcePath).toLowerCase();
    final safeExt = const {'.jpg', '.jpeg', '.png', '.webp'}.contains(ext) ? ext : '.jpg';
    final name = 'kos_${DateTime.now().microsecondsSinceEpoch}$safeExt';
    final target = p.join(dir.path, name);
    await File(sourcePath).copy(target);
    return target;
  }

  /// Menghapus file hanya bila berada di folder milik aplikasi.
  static Future<void> deleteIfOwned(String? path) async {
    if (path == null || path.startsWith('asset:')) return;
    try {
      final dir = await _dir();
      if (!p.isWithin(dir.path, path)) return;
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Pembersihan file bersifat best-effort; data DB tetap konsisten.
    }
  }
}
