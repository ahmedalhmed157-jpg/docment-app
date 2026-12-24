import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/error/failures.dart';
import '../../../core/platform/app_file.dart';
import 'saved_ocr_document.dart';

/// Browser storage implementation of the document history.
///
/// The serialized document list has exactly the same shape as the native
/// `documents.json`, and page images are kept in the browser file store under
/// opaque `webdoc://` keys. That keeps every UI call site unchanged.
class DocumentHistoryService {
  const DocumentHistoryService();

  static const String _documentsKey = 'web.documents';
  static const String _backupKey = 'web.documents.bak';

  Future<SharedPreferences> get _preferences => SharedPreferences.getInstance();

  Future<List<SavedOcrDocument>> getDocuments({
    bool includeDeleted = false,
  }) async {
    final preferences = await _preferences;
    final raw = preferences.getString(_documentsKey);
    if (raw == null || raw.isEmpty) {
      return _recoverFromBackup(preferences, includeDeleted: includeDeleted);
    }

    try {
      return _visible(_decodeDocuments(raw), includeDeleted);
    } catch (_) {
      return _recoverFromBackup(preferences, includeDeleted: includeDeleted);
    }
  }

  Future<List<SavedOcrDocument>> _recoverFromBackup(
    SharedPreferences preferences, {
    required bool includeDeleted,
  }) async {
    final backup = preferences.getString(_backupKey);
    if (backup == null || backup.isEmpty) {
      final raw = preferences.getString(_documentsKey);
      if (raw == null || raw.isEmpty) return <SavedOcrDocument>[];
      throw const DocumentStorageFailure();
    }

    late final List<SavedOcrDocument> documents;
    try {
      documents = _decodeDocuments(backup);
    } catch (_) {
      throw const DocumentStorageFailure();
    }
    await preferences.setString(_documentsKey, backup);
    return _visible(documents, includeDeleted);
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

    final persistentPaths = <String>[];
    for (var index = 0; index < imagePaths.length; index++) {
      final inputPath = imagePaths[index];
      if (inputPath.startsWith('webdoc://') && await appFileExists(inputPath)) {
        persistentPaths.add(inputPath);
        continue;
      }

      Uint8List? bytes;
      try {
        bytes = await readAppFileBytes(inputPath);
      } catch (_) {
        final previousPath =
            (previous != null && index < previous.imagePaths.length)
            ? previous.imagePaths[index]
            : null;
        if (previousPath != null && await appFileExists(previousPath)) {
          persistentPaths.add(previousPath);
          continue;
        }
        throw DocumentStorageFailure('Source image is missing: $inputPath');
      }

      final name = appFileName(inputPath);
      final extension = _extensionOf(name);
      final destination =
          'webdoc://$documentId/${index + 1}_'
          '${DateTime.now().microsecondsSinceEpoch}_${_randomSuffix()}$extension';
      try {
        await storeAppFileBytes(destination, bytes, name: name);
      } catch (_) {
        throw DocumentStorageFailure(
          'Unable to store source image for $inputPath',
        );
      }
      persistentPaths.add(destination);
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

    final remaining = documents
        .where((document) => !document.isDeleted)
        .toList();
    await _writeDocuments(remaining);
    await _deleteImages(deleted);
  }

  Future<void> _deleteImages(List<SavedOcrDocument> documents) async {
    for (final document in documents) {
      for (final path in document.imagePaths) {
        if (!path.startsWith('webdoc://')) continue;
        try {
          await deleteAppFile(path);
        } catch (_) {
          // The record is already gone; an orphaned blob is harmless.
        }
      }
    }
  }

  Future<void> _writeDocuments(List<SavedOcrDocument> documents) async {
    try {
      final payload = jsonEncode(
        documents.map((item) => item.toJson()).toList(),
      );
      final preferences = await _preferences;
      final current = preferences.getString(_documentsKey);
      if (current != null && current.isNotEmpty) {
        await preferences.setString(_backupKey, current);
      }
      await preferences.setString(_documentsKey, payload);
    } catch (error) {
      throw DocumentStorageFailure(
        'Unable to persist document history: $error',
      );
    }
  }

  String _extensionOf(String name) {
    final dot = name.lastIndexOf('.');
    if (dot < 0 || dot >= name.length - 1) return '.jpg';
    return name.substring(dot);
  }

  String _randomSuffix() {
    final random = Random.secure();
    return random.nextInt(1 << 30).toRadixString(36);
  }
}
