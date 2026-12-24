import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/document_history_service.dart';
import 'package:ocr_app/features/document_history/services/download_service.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _FakePathProvider extends PathProviderPlatform {
  _FakePathProvider(this.root);

  final String root;

  @override
  Future<String?> getApplicationDocumentsPath() async => root;

  @override
  Future<String?> getTemporaryPath() async => root;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('ocr_app_trash_test_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test(
    'deleting a document moves it to Trash instead of removing it',
    () async {
      const service = DocumentHistoryService();
      final document = await service.saveDocument(
        title: 'اختبار',
        source: 'ocr',
        imagePaths: const <String>[],
        extractedTexts: const <String>['نص'],
      );
      expect(await service.getDocuments(), hasLength(1));

      await service.moveToTrash(document.id);

      expect(await service.getDocuments(), isEmpty);
      final trash = await service.getDeletedDocuments();
      expect(trash, hasLength(1));
      expect(trash.single.id, document.id);
      expect(trash.single.isDeleted, isTrue);
      expect(trash.single.deletedAt, isNotNull);
    },
  );

  test('restoring and permanently deleting a document works', () async {
    const service = DocumentHistoryService();
    final document = await service.saveDocument(
      title: 'اختبار',
      source: 'scan',
      imagePaths: const <String>[],
      extractedTexts: const <String>[],
    );

    await service.moveToTrash(document.id);
    await service.restoreDocument(document.id);
    expect(await service.getDocuments(), hasLength(1));
    expect(await service.getDeletedDocuments(), isEmpty);

    await service.moveToTrash(document.id);
    await service.permanentlyDeleteDocument(document.id);
    expect(await service.getDocuments(includeDeleted: true), isEmpty);
  });

  test('deleting a downloaded file moves it to Trash', () async {
    const service = DownloadService();
    final entry = await service.saveBytes(
      bytes: Uint8List.fromList(<int>[1, 2, 3, 4]),
      fileName: 'report',
      extension: 'pdf',
    );
    expect(await service.list(), hasLength(1));

    await service.moveToTrash(entry);

    expect(await service.list(), isEmpty);
    final trash = await service.trashed();
    expect(trash, hasLength(1));
    expect(trash.single.name, entry.name);
    expect(await File(trash.single.path).exists(), isTrue);

    await service.restore(trash.single);
    expect(await service.list(), hasLength(1));
    expect(await service.trashed(), isEmpty);
  });

  test('emptying the download Trash deletes the files', () async {
    const service = DownloadService();
    final entry = await service.saveBytes(
      bytes: Uint8List.fromList(<int>[1, 2, 3]),
      fileName: 'image',
      extension: 'png',
    );

    await service.moveToTrash(entry);
    final trashed = await service.trashed();
    expect(trashed, hasLength(1));

    await service.emptyTrash();
    expect(await service.trashed(), isEmpty);
    expect(await File(trashed.single.path).exists(), isFalse);
  });
}
