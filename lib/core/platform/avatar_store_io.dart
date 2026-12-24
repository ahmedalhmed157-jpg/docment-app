import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'app_file.dart';

class AvatarStore {
  const AvatarStore();

  Future<String?> resolveStoredAvatar(String? storedPath) async {
    if (storedPath == null || storedPath.isEmpty) return null;
    final file = File(storedPath);
    return await file.exists() ? storedPath : null;
  }

  Future<String?> persistAvatar(AppFile source) async {
    try {
      final appDirectory = await getApplicationDocumentsDirectory();
      final directory = Directory(
        '${appDirectory.path}${Platform.pathSeparator}ocr_app_history',
      );
      if (!await directory.exists()) {
        await directory.create(recursive: true);
      }
      final extension = _extensionOf(source.path);
      final destination = File(
        '${directory.path}${Platform.pathSeparator}avatar$extension',
      );
      await source.copy(destination.path);
      return destination.path;
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> readAvatarBytes(String path) async {
    try {
      return await File(path).readAsBytes();
    } catch (_) {
      return null;
    }
  }

  String _extensionOf(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot < path.length - 6) return '.jpg';
    return path.substring(dot);
  }
}
