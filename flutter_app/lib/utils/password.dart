import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Hash password SHA-256 + salt acak per akun (AUTH-3). Password tidak pernah
/// disimpan sebagai teks biasa, termasuk di preferences.
class PasswordHasher {
  PasswordHasher._();

  static final Random _random = Random.secure();

  static String newSalt() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String hash(String password, String salt) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static bool verify(String password, String salt, String expectedHash) {
    final actual = hash(password, salt);
    // Perbandingan panjang tetap agar tidak bocor lewat waktu eksekusi.
    if (actual.length != expectedHash.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expectedHash.codeUnitAt(i);
    }
    return diff == 0;
  }
}
