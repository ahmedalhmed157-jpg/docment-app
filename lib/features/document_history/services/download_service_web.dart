import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/app_file.dart';
import 'download_entry.dart';

/// Browser-backed downloads and trash. `DownloadEntry.path` is an opaque key,
/// while the exported bytes live in the shared browser file store.
class DownloadService {
  const DownloadService();

  static const String _recordsKey = 'web.downloads';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  Future<List<Map<String, dynamic>>> _readRecords() async {
    final preferences = await _preferences;
    final raw = preferences.getString(_recordsKey);
    if (raw == null || raw.isEmpty) return <Map<String, dynamic>>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <Map<String, dynamic>>[];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return <Map<String, dynamic>>[];
    }
  }

  Future<void> _writeRecords(List<Map<String, dynamic>> records) async {
    final preferences = await _preferences;
    await preferences.setString(_recordsKey, jsonEncode(records));
  }

  Future<DownloadEntry> saveBytes({
    required Uint8List bytes,
    required String fileName,
    required String extension,
  }) async {
    final safeExtension = extension.startsWith('.')
        ? extension.substring(1)
        : extension;
    final name = _sanitize(fileName, safeExtension);
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final suffix = Random.secure().nextInt(1 << 30).toRadixString(36);
    final path = 'webdownload://$stamp$suffix.$safeExtension';

    await storeAppFileBytes(path, bytes, name: name);
    final records = await _readRecords();
    records.add(<String, dynamic>{
      'path': path,
      'name': name,
      'extension': safeExtension,
      'size': bytes.length,
      'modifiedAt': DateTime.now().toIso8601String(),
      'trashed': false,
    });
    await _writeRecords(records);
    return DownloadEntry(
      path: path,
      name: name,
      extension: safeExtension,
      size: bytes.length,
      modifiedAt: DateTime.now(),
    );
  }

  Future<List<DownloadEntry>> list() async => _entries(trashed: false);

  Future<List<DownloadEntry>> trashed() async => _entries(trashed: true);

  Future<List<DownloadEntry>> _entries({required bool trashed}) async {
    final records = await _readRecords();
    final entries = records
        .where((record) => (record['trashed'] as bool? ?? false) == trashed)
        .map(_entryFrom)
        .toList();
    entries.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return entries;
  }

  DownloadEntry _entryFrom(Map<String, dynamic> record) {
    final path = record['path'] as String? ?? '';
    return DownloadEntry(
      path: path,
      name: record['name'] as String? ?? appFileName(path),
      extension: record['extension'] as String? ?? '',
      size: record['size'] as int? ?? 0,
      modifiedAt:
          DateTime.tryParse(record['modifiedAt'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  Future<bool> moveToTrash(DownloadEntry entry) async =>
      _setTrashed(entry.path, true);

  Future<bool> restore(DownloadEntry entry) async =>
      _setTrashed(entry.path, false);

  Future<bool> _setTrashed(String path, bool trashed) async {
    final records = await _readRecords();
    final index = records.indexWhere((record) => record['path'] == path);
    if (index < 0) return false;
    records[index]['trashed'] = trashed;
    await _writeRecords(records);
    return true;
  }

  Future<void> deletePermanently(DownloadEntry entry) async {
    final records = await _readRecords();
    records.removeWhere((record) => record['path'] == entry.path);
    await _writeRecords(records);
    await deleteAppFile(entry.path);
  }

  Future<void> emptyTrash() async {
    final records = await _readRecords();
    final trashedRecords = records
        .where((record) => record['trashed'] as bool? ?? false)
        .toList();
    if (trashedRecords.isEmpty) return;

    final remaining = records
        .where((record) => (record['trashed'] as bool? ?? false) == false)
        .toList();
    await _writeRecords(remaining);
    for (final record in trashedRecords) {
      final path = record['path'] as String?;
      if (path != null) await deleteAppFile(path);
    }
  }

  Future<bool> delete(DownloadEntry entry) => moveToTrash(entry);

  String _sanitize(String fileName, String extension) {
    var base = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final lastDot = base.lastIndexOf('.');
    if (lastDot > 0) base = base.substring(0, lastDot);
    if (base.isEmpty) base = 'download';
    return '$base.$extension';
  }
}
