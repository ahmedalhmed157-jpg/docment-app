import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'download_entry.dart';

/// Keeps a local copy of every exported file so the Library > Downloads
/// section can show and reopen them later.
class DownloadService {
  const DownloadService();

  Future<Directory> _downloadsDirectory() async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final directory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}ocr_app_history'
      '${Platform.pathSeparator}downloads',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<DownloadEntry> saveBytes({
    required Uint8List bytes,
    required String fileName,
    required String extension,
  }) async {
    final directory = await _downloadsDirectory();
    final safeExtension = extension.startsWith('.')
        ? extension.substring(1)
        : extension;
    final name = _sanitize(fileName, safeExtension);
    var file = File('${directory.path}${Platform.pathSeparator}$name');
    if (await file.exists()) {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      file = File(
        '${directory.path}${Platform.pathSeparator}'
        '${_withoutExtension(name)}_$stamp.$safeExtension',
      );
    }
    await file.writeAsBytes(bytes, flush: true);
    return _entryFor(file);
  }

  Future<List<DownloadEntry>> list() async {
    final directory = await _downloadsDirectory();
    return _listDirectory(directory);
  }

  /// Files removed by the user. They stay on disk until the trash is emptied,
  /// so a delete from Downloads can always be undone.
  Future<List<DownloadEntry>> trashed() async {
    final directory = await _trashDirectory();
    return _listDirectory(directory);
  }

  /// Soft-deletes a downloaded file by moving it into the trash directory.
  /// Returns false when the source file no longer exists.
  Future<bool> moveToTrash(DownloadEntry entry) async {
    final file = File(entry.path);
    if (!await file.exists()) return false;
    final directory = await _trashDirectory();
    await _moveFile(file, directory);
    return true;
  }

  /// Returns false when the trashed file no longer exists.
  Future<bool> restore(DownloadEntry entry) async {
    final file = File(entry.path);
    if (!await file.exists()) return false;
    final directory = await _downloadsDirectory();
    await _moveFile(file, directory);
    return true;
  }

  /// Permanently removes a single file from the trash.
  Future<void> deletePermanently(DownloadEntry entry) async {
    final file = File(entry.path);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> emptyTrash() async {
    final directory = await _trashDirectory();
    if (!await directory.exists()) return;
    await for (final entity in directory.list()) {
      if (entity is File) {
        try {
          await entity.delete();
        } on FileSystemException {
          // The record is gone from the list; an orphaned file is harmless.
        }
      }
    }
  }

  /// Backwards-compatible alias: deleting a download now moves it to Trash.
  Future<bool> delete(DownloadEntry entry) => moveToTrash(entry);

  Future<Directory> _trashDirectory() async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final directory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}ocr_app_history'
      '${Platform.pathSeparator}trash_downloads',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<List<DownloadEntry>> _listDirectory(Directory directory) async {
    final entries = <DownloadEntry>[];
    await for (final entity in directory.list()) {
      if (entity is File) {
        try {
          entries.add(await _entryFor(entity));
        } catch (_) {
          // Ignore files that disappear while listing.
        }
      }
    }
    entries.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return entries;
  }

  Future<void> _moveFile(File source, Directory targetDirectory) async {
    final name = source.path.split(Platform.pathSeparator).last;
    final target = await _uniqueFile(targetDirectory, name);
    try {
      await source.rename(target.path);
    } on FileSystemException {
      // Renaming can fail across mount points; fall back to copy + delete.
      await source.copy(target.path);
      await source.delete();
    }
  }

  Future<File> _uniqueFile(Directory directory, String name) async {
    var file = File('${directory.path}${Platform.pathSeparator}$name');
    if (!await file.exists()) return file;

    final dot = name.lastIndexOf('.');
    final base = dot > 0 ? name.substring(0, dot) : name;
    final extension = dot > 0 ? name.substring(dot) : '';
    final stamp = DateTime.now().millisecondsSinceEpoch;
    var counter = 0;
    do {
      file = File(
        '${directory.path}${Platform.pathSeparator}'
        '${base}_${stamp}_${counter++}$extension',
      );
    } while (await file.exists());
    return file;
  }

  Future<DownloadEntry> _entryFor(File file) async {
    final stat = await file.stat();
    final name = file.path.split(Platform.pathSeparator).last;
    final dot = name.lastIndexOf('.');
    return DownloadEntry(
      path: file.path,
      name: name,
      extension: dot > 0 ? name.substring(dot + 1) : '',
      size: stat.size,
      modifiedAt: stat.modified,
    );
  }

  String _sanitize(String fileName, String extension) {
    var base = fileName.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
    final lastDot = base.lastIndexOf('.');
    if (lastDot > 0) base = base.substring(0, lastDot);
    if (base.isEmpty) base = 'download';
    return '$base.$extension';
  }

  String _withoutExtension(String name) {
    final dot = name.lastIndexOf('.');
    return dot > 0 ? name.substring(0, dot) : name;
  }
}
