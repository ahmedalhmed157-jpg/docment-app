import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

const String _bytesPrefix = 'web.file.bytes.';
const String _namesKey = 'web.file.names';

final Map<String, Uint8List> _memory = <String, Uint8List>{};
Map<String, String>? _names;
bool _namesLoaded = false;

/// Browser-side equivalent of a native `File`. The path is an opaque key; the
/// bytes are stored in the browser-backed file store so images survive a page
/// reload and can still be rendered with `Image.memory`.
class AppFile {
  AppFile({required this.path, required this.name, this.bytes});

  final String path;
  final String name;
  final Uint8List? bytes;

  Future<Uint8List> readAsBytes() async {
    final local = bytes;
    if (local != null) return local;
    return readAppFileBytes(path);
  }
}

Future<void> _ensureNames() async {
  if (_namesLoaded) return;
  final preferences = await SharedPreferences.getInstance();
  final raw = preferences.getString(_namesKey);
  _names = raw == null
      ? <String, String>{}
      : Map<String, String>.from(jsonDecode(raw) as Map<String, dynamic>);
  _namesLoaded = true;
}

String _keyFor(String path) =>
    '$_bytesPrefix${base64Url.encode(utf8.encode(path))}';

String _baseName(String path) {
  final normalized = path.replaceAll(r'\', '/');
  final segments = normalized.split('/').where((part) => part.isNotEmpty);
  return segments.isEmpty ? path : segments.last;
}

Future<AppFile> makeAppFile({
  required String path,
  required String name,
  Uint8List? bytes,
}) async {
  final data = bytes ?? await readAppFileBytes(path);
  await storeAppFileBytes(path, data, name: name);
  return AppFile(path: path, name: name, bytes: data);
}

AppFile appFileFromPath(String path) {
  return AppFile(path: path, name: _names?[path] ?? _baseName(path));
}

Future<Uint8List> readAppFileBytes(String path) async {
  final memoryBytes = _memory[path];
  if (memoryBytes != null) return memoryBytes;

  final preferences = await SharedPreferences.getInstance();
  final encoded = preferences.getString(_keyFor(path));
  if (encoded == null) {
    throw StateError('No web-stored file found for $path');
  }
  final bytes = base64.decode(encoded);
  _memory[path] = bytes;
  return bytes;
}

Future<bool> appFileExists(String path) async {
  if (_memory.containsKey(path)) return true;
  await _ensureNames();
  final preferences = await SharedPreferences.getInstance();
  return preferences.containsKey(_keyFor(path));
}

String appFileName(String path) {
  return _names?[path] ?? _baseName(path);
}

Future<void> storeAppFileBytes(
  String path,
  Uint8List bytes, {
  String? name,
}) async {
  _memory[path] = bytes;
  await _ensureNames();
  final names = _names!;
  if (name != null && name.isNotEmpty) names[path] = name;

  final preferences = await SharedPreferences.getInstance();
  await preferences.setString(_keyFor(path), base64.encode(bytes));
  await preferences.setString(_namesKey, jsonEncode(names));
}

Future<void> deleteAppFile(String path) async {
  _memory.remove(path);
  await _ensureNames();
  _names!.remove(path);

  final preferences = await SharedPreferences.getInstance();
  await preferences.remove(_keyFor(path));
  await preferences.setString(_namesKey, jsonEncode(_names!));
}
