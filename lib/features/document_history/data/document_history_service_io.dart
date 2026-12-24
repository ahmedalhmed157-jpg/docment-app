import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../core/error/failures.dart';
import 'saved_ocr_document.dart';

/// Stores document history and copies scanned images out of temporary folders
/// so the user can reopen them after closing the app.
class DocumentHistoryService {
  const DocumentHistoryService();

  Future<Directory> _historyDirectory() async {
    final appDirectory = await getApplicationDocumentsDirectory();
    final directory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}ocr_app_history',
    );
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }

  Future<File> _historyFile() async {
    final directory = await _historyDirectory();
    return File('${directory.path}${Platform.pathSeparator}documents.json');
  }

  File _backupFile(File primary) => File('${primary.path}.bak');

  File _tempFile(File primary) => File('${primary.path}.tmp');

  Future<List<SavedOcrDocument>> getDocuments({
    bool includeDeleted = false,
  }) async {
    final file = await _historyFile();
    // A fresh install has neither a primary nor a backup file; that is not an
    // error. If the primary is missing but a backup exists, an interrupted
    // atomic write left the last good store in the backup, so recover it
    // rather than silently reporting an empty history.
    if (await FileSystemEntity.type(file.path) ==
        FileSystemEntityType.notFound) {
      if (await _backupFile(file).exists()) {
        return _recoverFromBackup(file, includeDeleted: includeDeleted);
      }
      return <SavedOcrDocument>[];
    }

    final String content;
    try {
      content = await file.readAsString();
    } catch (_) {
      return _recoverFromBackup(file, includeDeleted: includeDeleted);
    }

    final List<SavedOcrDocument> documents;
    try {
      documents = _decodeDocuments(content);
    } catch (_) {
      return _recoverFromBackup(file, includeDeleted: includeDeleted);
    }
    return _visible(documents, includeDeleted);
  }

  /// Corrupt or unreadable primary data is recoverable from the last good
  /// backup written by [_writeDocuments]. Without one the store is unusable.
  Future<List<SavedOcrDocument>> _recoverFromBackup(
    File primary, {
    required bool includeDeleted,
  }) async {
    final backup = _backupFile(primary);
    if (!await backup.exists()) throw const DocumentStorageFailure();

    final String content;
    try {
      content = await backup.readAsString();
      _decodeDocuments(content);
    } catch (_) {
      throw const DocumentStorageFailure();
    }

    await _restorePrimary(primary, content);
    return _visible(_decodeDocuments(content), includeDeleted);
  }

  /// Replaces a corrupt primary without rotating away the good backup file.
  Future<void> _restorePrimary(File primary, String content) async {
    try {
      await primary.writeAsString(content, flush: true);
    } catch (_) {
      // Best effort: the recovered documents are returned either way and the
      // backup file is still available for the next attempt.
    }
  }

  List<SavedOcrDocument> _decodeDocuments(String content) {
    final decoded = jsonDecode(content);
    if (decoded is! List) {
      throw const FormatException('Document history must be a JSON list.');
    }
    return decoded
        .whereType<Map<String, dynamic>>()
        .map(SavedOcrDocument.fromJson)
        .where((document) => document.id.isNotEmpty)
        .toList();
  }

  List<SavedOcrDocument> _visible(
    List<SavedOcrDocument> documents,
    bool includeDeleted,
  ) {
    final result = documents
        .where((document) => includeDeleted || !document.isDeleted)
        .toList();
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  Future<List<SavedOcrDocument>> getDeletedDocuments() async {
    final documents = await getDocuments(includeDeleted: true);
    final deleted = documents.where((document) => document.isDeleted).toList();
    deleted.sort((a, b) {
      final aDate = a.deletedAt ?? a.updatedAt;
      final bDate = b.deletedAt ?? b.updatedAt;
      return bDate.compareTo(aDate);
    });
    return deleted;
  }

  /// Documents the user explicitly saved to the Library. Everything else is
  /// still available in History as a recent edit.
  Future<List<SavedOcrDocument>> getSavedDocuments() async {
    final documents = await getDocuments();
    return documents
        .where((document) => document.isSaved)
        .toList(growable: false);
  }

  Future<SavedOcrDocument?> setSaved(String id, bool isSaved) async {
    final document = await getDocument(id);
    if (document == null) return null;
    return updateDocument(document.copyWith(isSaved: isSaved));
  }

  Future<SavedOcrDocument?> getDocument(String id) async {
    final documents = await getDocuments(includeDeleted: true);
    for (final document in documents) {
      if (document.id == id) return document;
    }
    return null;
  }

  Future<SavedOcrDocument> saveDocument({
    String? id,
    required String title,
    required String source,
    required List<String> imagePaths,
    required List<String> extractedTexts,
    Map<String, dynamic>? receiptData,
    Map<String, dynamic>? smartData,
  }) async {
    final existingDocuments = await getDocuments(includeDeleted: true);
    final documentId = id ?? DateTime.now().microsecondsSinceEpoch.toString();
    SavedOcrDocument? previous;
    for (final document in existingDocuments) {
      if (document.id == documentId) {
        previous = document;
        break;
      }
    }

    final historyDirectory = await _historyDirectory();
    final imageDirectory = Directory(
      '${historyDirectory.path}${Platform.pathSeparator}images',
    );
    if (!await imageDirectory.exists()) {
      await imageDirectory.create(recursive: true);
    }

    final persistentPaths = <String>[];
    for (var index = 0; index < imagePaths.length; index++) {
      final inputPath = imagePaths[index];
      final inputFile = File(inputPath);

      if (!await inputFile.exists()) {
        final previousPath =
            (previous != null && index < previous.imagePaths.length)
            ? previous.imagePaths[index]
            : null;
        if (previousPath != null && await File(previousPath).exists()) {
          persistentPaths.add(previousPath);
        } else {
          throw DocumentStorageFailure('Source image is missing: $inputPath');
        }
        continue;
      }

      final normalizedInput = inputFile.absolute.path;
      final normalizedImagesDirectory =
          '${imageDirectory.absolute.path}${Platform.pathSeparator}';
      if (normalizedInput.startsWith(normalizedImagesDirectory)) {
        persistentPaths.add(normalizedInput);
        continue;
      }

      final originalName = inputPath.split(Platform.pathSeparator).last;
      final extensionIndex = originalName.lastIndexOf('.');
      final extension = extensionIndex > 0
          ? originalName.substring(extensionIndex)
          : '.jpg';
      final destination = File(
        '${imageDirectory.path}${Platform.pathSeparator}'
        '${documentId}_${index + 1}_${DateTime.now().microsecondsSinceEpoch}$extension',
      );
      try {
        await inputFile.copy(destination.path);
        persistentPaths.add(destination.path);
      } on FileSystemException {
        // A temp/source path is not durable: fail instead of persisting it.
        throw DocumentStorageFailure(
          'Unable to copy source image into app storage: $inputPath',
        );
      }
    }

    final now = DateTime.now();
    final document = SavedOcrDocument(
      id: documentId,
      title: title.trim().isEmpty ? 'Saved document' : title.trim(),
      source: source,
      imagePaths: persistentPaths,
      extractedTexts: List<String>.generate(
        persistentPaths.length,
        (index) => index < extractedTexts.length ? extractedTexts[index] : '',
        growable: false,
      ),
      receiptData: receiptData ?? previous?.receiptData,
      smartData: smartData ?? previous?.smartData,
      createdAt: previous?.createdAt ?? now,
      updatedAt: now,
      isDeleted: previous?.isDeleted ?? false,
      deletedAt: previous?.deletedAt,
      lockCodeHash: previous?.lockCodeHash,
      isSaved: previous?.isSaved ?? false,
    );

    final updated = <SavedOcrDocument>[
      document,
      ...existingDocuments.where((item) => item.id != documentId),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));

    await _writeDocuments(updated);
    return document;
  }

  Future<SavedOcrDocument?> updateDocument(
    SavedOcrDocument document, {
    bool touchUpdatedAt = true,
  }) async {
    final documents = await getDocuments(includeDeleted: true);
    final index = documents.indexWhere((item) => item.id == document.id);
    if (index < 0) return null;

    final updatedDocument = touchUpdatedAt
        ? document.copyWith(updatedAt: DateTime.now())
        : document;
    documents[index] = updatedDocument;
    documents.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    await _writeDocuments(documents);
    return updatedDocument;
  }

  Future<SavedOcrDocument?> updateTexts(
    String id,
    List<String> extractedTexts, {
    Map<String, dynamic>? receiptData,
    bool clearReceiptData = false,
    Map<String, dynamic>? smartData,
    bool clearSmartData = false,
  }) async {
    final document = await getDocument(id);
    if (document == null) return null;
    return updateDocument(
      document.copyWith(
        extractedTexts: List<String>.of(extractedTexts),
        receiptData: receiptData,
        clearReceiptData: clearReceiptData,
        smartData: smartData,
        clearSmartData: clearSmartData,
      ),
    );
  }

  Future<bool> setLockCode(String id, String? lockCodeHash) async {
    final document = await getDocument(id);
    if (document == null) return false;
    final updated = await updateDocument(
      document.copyWith(
        lockCodeHash: lockCodeHash,
        clearLockCodeHash: lockCodeHash == null || lockCodeHash.isEmpty,
      ),
    );
    return updated != null;
  }

  Future<void> moveToTrash(String id) async {
    final document = await getDocument(id);
    if (document == null) return;
    await updateDocument(
      document.copyWith(isDeleted: true, deletedAt: DateTime.now()),
    );
  }

  Future<void> restoreDocument(String id) async {
    final document = await getDocument(id);
    if (document == null) return;
    await updateDocument(
      document.copyWith(isDeleted: false, clearDeletedAt: true),
    );
  }

  Future<void> permanentlyDeleteDocument(String id) async {
    final documents = await getDocuments(includeDeleted: true);
    final removed = documents.where((document) => document.id == id).toList();
    final updated = documents.where((document) => document.id != id).toList();
    await _writeDocuments(updated);
    await _deleteImages(removed);
  }

  Future<void> emptyTrash() async {
    final documents = await getDocuments(includeDeleted: true);
    final deleted = documents.where((document) => document.isDeleted).toList();
    if (deleted.isEmpty) return;

    // A single atomic write commits the whole operation; image cleanup is best
    // effort and never masks a persistence failure.
    final remaining = documents
        .where((document) => !document.isDeleted)
        .toList();
    await _writeDocuments(remaining);
    await _deleteImages(deleted);
  }

  Future<void> _deleteImages(List<SavedOcrDocument> documents) async {
    final historyDirectory = await _historyDirectory();
    final imagePrefix =
        '${historyDirectory.path}${Platform.pathSeparator}images${Platform.pathSeparator}';
    for (final document in documents) {
      for (final path in document.imagePaths) {
        if (!path.startsWith(imagePrefix)) continue;
        try {
          final image = File(path);
          if (await image.exists()) await image.delete();
        } on FileSystemException {
          // The record is already removed; an orphaned image is harmless.
        }
      }
    }
  }

  /// Writes through a temp file, rotates the previous primary into the backup
  /// and then promotes the temp file. Recovery happens before rethrowing.
  Future<void> _writeDocuments(List<SavedOcrDocument> documents) async {
    final file = await _historyFile();
    final backup = _backupFile(file);
    final temp = _tempFile(file);
    final payload = jsonEncode(documents.map((item) => item.toJson()).toList());

    var primaryMoved = false;
    try {
      await temp.writeAsString(payload, flush: true);
      if (await file.exists()) {
        if (await backup.exists()) await backup.delete();
        await file.rename(backup.path);
        primaryMoved = true;
      }
      await temp.rename(file.path);
    } catch (error) {
      try {
        if (primaryMoved && await backup.exists()) {
          // The primary was rotated, so the backup is the last good copy.
          if (await file.exists()) await file.delete();
          await backup.rename(file.path);
        } else if (await temp.exists()) {
          // The primary was never touched: discard the incomplete temp file.
          await temp.delete();
        }
      } catch (_) {
        // Best-effort rollback; the original failure is what matters.
      }
      throw DocumentStorageFailure(
        'Unable to persist document history: $error',
      );
    }
  }
}
