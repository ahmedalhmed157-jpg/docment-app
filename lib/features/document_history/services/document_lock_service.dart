import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Hashes and verifies the four-or-more digit security codes used to lock a
/// document before its OCR text can be edited.
///
/// New hashes use PBKDF2-HMAC-SHA256 with a random salt. Legacy SHA-256 hashes
/// produced by the older, fixed-prefix scheme are still accepted on verify so
/// existing demo data remains readable.
class DocumentLockService {
  static const int _iterations = 100000;
  static const int _saltLength = 16;
  static const String _formatPrefix = 'pbkdf2';
  static const String _legacyPrefix = r'ocr_app_lock:';

  const DocumentLockService();

  /// Returns `pbkdf2$100000$<saltBase64>$<hashBase64>`.
  String generateHash(String code) {
    final random = Random.secure();
    final salt = List<int>.generate(
      _saltLength,
      (_) => random.nextInt(256),
      growable: false,
    );
    final hash = _deriveKey(code.trim(), salt, _iterations);
    return '$_formatPrefix\$$_iterations\$${base64Encode(salt)}\$${base64Encode(hash)}';
  }

  bool verify(String code, String? storedHash) {
    if (storedHash == null || storedHash.isEmpty) return true;
    final trimmedCode = code.trim();

    if (storedHash.startsWith(_formatPrefix)) {
      final parts = storedHash.split(r'$');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[1]);
      if (iterations == null || iterations <= 0) return false;

      final List<int> salt;
      final List<int> expected;
      try {
        salt = base64Decode(parts[2]);
        expected = base64Decode(parts[3]);
      } catch (_) {
        return false;
      }
      if (salt.isEmpty || expected.isEmpty) return false;

      final actual = _deriveKey(trimmedCode, salt, iterations);
      return _constantTimeEquals(actual, expected);
    }

    // Legacy demo data: sha256('ocr_app_lock:<code>') as 64 lowercase hex chars.
    final expected = _hexToBytes(storedHash);
    if (expected == null) return false;
    final actual = sha256
        .convert(utf8.encode('$_legacyPrefix$trimmedCode'))
        .bytes;
    return _constantTimeEquals(actual, expected);
  }

  bool isValidCode(String code) {
    final trimmed = code.trim();
    return trimmed.length >= 4 && RegExp(r'^[0-9]+$').hasMatch(trimmed);
  }

  /// PBKDF2 with HMAC-SHA256 and a 32-byte derived key (one output block).
  List<int> _deriveKey(String code, List<int> salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(code));
    final firstBlock = <int>[...salt, 0, 0, 0, 1];
    var block = hmac.convert(firstBlock).bytes;
    final derived = List<int>.from(block);
    for (var round = 1; round < iterations; round++) {
      block = hmac.convert(block).bytes;
      for (var index = 0; index < derived.length; index++) {
        derived[index] ^= block[index];
      }
    }
    return derived;
  }

  /// Compares every byte so the result does not depend on where a mismatch is.
  bool _constantTimeEquals(List<int> a, List<int> b) {
    var difference = a.length ^ b.length;
    final shared = a.length < b.length ? a.length : b.length;
    for (var index = 0; index < shared; index++) {
      difference |= a[index] ^ b[index];
    }
    for (var index = shared; index < a.length; index++) {
      difference |= a[index];
    }
    for (var index = shared; index < b.length; index++) {
      difference |= b[index];
    }
    return difference == 0;
  }

  List<int>? _hexToBytes(String value) {
    if (value.length != 64) return null;
    final bytes = <int>[];
    for (var index = 0; index < value.length; index += 2) {
      final high = _hexDigit(value.codeUnitAt(index));
      final low = _hexDigit(value.codeUnitAt(index + 1));
      if (high < 0 || low < 0) return null;
      bytes.add((high << 4) | low);
    }
    return bytes;
  }

  int _hexDigit(int codeUnit) {
    if (codeUnit >= 48 && codeUnit <= 57) return codeUnit - 48;
    if (codeUnit >= 97 && codeUnit <= 102) return codeUnit - 87;
    if (codeUnit >= 65 && codeUnit <= 70) return codeUnit - 55;
    return -1;
  }
}
