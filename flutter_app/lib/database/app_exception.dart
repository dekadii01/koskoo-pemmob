import 'package:sqflite/sqflite.dart';

/// Kesalahan data yang aman ditampilkan ke pengguna (bahasa Indonesia).
class DataException implements Exception {
  const DataException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Akses ditolak karena role/kepemilikan tidak sesuai (AUTH-8, aturan 6 & 11).
class AccessDenied extends DataException {
  const AccessDenied([super.message = 'Data ini tidak tersedia untuk akunmu.']);
}

/// Sesi tidak lagi valid (user dihapus/nonaktif).
class SessionInvalid extends DataException {
  const SessionInvalid([super.message = 'Sesi berakhir. Silakan masuk kembali.']);
}

/// Database di perangkat dibuat oleh versi aplikasi yang lebih baru.
class DatabaseTooNew extends DataException {
  const DatabaseTooNew()
      : super('Data di perangkat ini dibuat oleh versi Koswata yang lebih baru. Pasang versi terbaru; datamu tidak diubah.');
}

/// Menerjemahkan pelanggaran constraint SQLite menjadi pesan ramah.
DataException friendlyDbError(Object error, {String? unique, String? foreignKey, String? fallback}) {
  if (error is DataException) return error;
  if (error is DatabaseException) {
    if (error.isUniqueConstraintError()) {
      return DataException(unique ?? 'Data yang sama sudah tercatat.');
    }
    final text = error.toString();
    if (text.contains('FOREIGN KEY')) {
      return DataException(foreignKey ?? 'Data masih dipakai oleh data lain sehingga tidak dapat diubah atau dihapus.');
    }
    if (text.contains('CHECK constraint')) {
      return DataException(fallback ?? 'Ada nilai yang tidak valid. Periksa kembali isian form.');
    }
  }
  return DataException(fallback ?? 'Terjadi kesalahan saat menyimpan data. Coba lagi.');
}
