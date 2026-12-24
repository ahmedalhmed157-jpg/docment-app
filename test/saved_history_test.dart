import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/document_history_service.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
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
    root = await Directory.systemTemp.createTemp('ocr_app_saved_test_');
    PathProviderPlatform.instance = _FakePathProvider(root.path);
  });

  tearDown(() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  });

  test('new documents stay in History until they are saved', () async {
    const service = DocumentHistoryService();
    final document = await service.saveDocument(
      title: 'اختبار',
      source: 'ocr',
      imagePaths: const <String>[],
      extractedTexts: const <String>['نص'],
    );

    expect(document.isSaved, isFalse);
    expect(await service.getSavedDocuments(), isEmpty);
    expect(await service.getDocuments(), hasLength(1));

    final saved = await service.setSaved(document.id, true);
    expect(saved, isNotNull);
    expect(saved!.isSaved, isTrue);

    final savedDocuments = await service.getSavedDocuments();
    expect(savedDocuments, hasLength(1));
    expect(savedDocuments.single.id, document.id);
  });

  test('removing a saved document keeps it in History', () async {
    const service = DocumentHistoryService();
    final document = await service.saveDocument(
      title: 'اختبار',
      source: 'scan',
      imagePaths: const <String>[],
      extractedTexts: const <String>[],
    );
    await service.setSaved(document.id, true);

    final unsaved = await service.setSaved(document.id, false);
    expect(unsaved, isNotNull);
    expect(unsaved!.isSaved, isFalse);
    expect(await service.getSavedDocuments(), isEmpty);
    expect(await service.getDocuments(), hasLength(1));
  });

  test('legacy documents without isSaved are treated as saved', () {
    final document = SavedOcrDocument.fromJson(<String, dynamic>{
      'id': 'legacy',
      'title': 'قديم',
      'source': 'ocr',
      'imagePaths': <String>[],
      'extractedTexts': <String>['نص'],
      'createdAt': DateTime(2025).toIso8601String(),
      'updatedAt': DateTime(2025).toIso8601String(),
    });

    expect(document.isSaved, isTrue);
  });

  test('legacy history files keep showing up in Saved', () async {
    final directory = Directory(
      '${root.path}${Platform.pathSeparator}ocr_app_history',
    );
    await directory.create(recursive: true);
    final file = File(
      '${directory.path}${Platform.pathSeparator}documents.json',
    );
    await file.writeAsString(
      jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'legacy-doc',
          'title': 'قديم',
          'source': 'ocr',
          'imagePaths': <String>[],
          'extractedTexts': <String>[],
          'createdAt': DateTime(2025).toIso8601String(),
          'updatedAt': DateTime(2025).toIso8601String(),
        },
      ]),
    );

    const service = DocumentHistoryService();
    final saved = await service.getSavedDocuments();
    expect(saved, hasLength(1));
    expect(saved.single.id, 'legacy-doc');
  });
}
