import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_file.dart';

class AvatarStore {
  const AvatarStore();

  static const String syntheticPath = 'avatar://local';
  static const String _bytesKey = 'web.avatar.bytes';

  Future<String?> resolveStoredAvatar(String? storedPath) async {
    if (storedPath != syntheticPath) return null;
    final preferences = await SharedPreferences.getInstance();
    return preferences.containsKey(_bytesKey) ? syntheticPath : null;
  }

  Future<String?> persistAvatar(AppFile source) async {
    try {
      final bytes = await source.readAsBytes();
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_bytesKey, base64.encode(bytes));
      return syntheticPath;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readAvatarBytes(String path) async {
    if (path != syntheticPath) return null;
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(_bytesKey);
      if (encoded == null) return null;
      return base64.decode(encoded);
    } catch (_) {
      return null;
    }
  }
}
