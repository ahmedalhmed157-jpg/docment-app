import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';

void main() {
  test('source paths and filters survive document serialization', () {
    final document = SavedOcrDocument(
      id: 'doc',
      title: 'وصل',
      source: 'ocr',
      imagePaths: const <String>['processed.jpg'],
      sourceImagePaths: const <String>['original.jpg'],
      imageFilters: const <String>['grayscale'],
      extractedTexts: const <String>['نص'],
      createdAt: DateTime(2026, 11, 25),
      updatedAt: DateTime(2026, 11, 25),
    );

    final restored = SavedOcrDocument.fromJson(document.toJson());

    expect(restored.effectiveSourceImagePaths, ['original.jpg']);
    expect(restored.imageFilters, ['grayscale']);

    final legacy = SavedOcrDocument.fromJson(<String, dynamic>{
      'id': 'legacy',
      'title': 'قديم',
      'source': 'ocr',
      'imagePaths': <String>['only.jpg'],
      'extractedTexts': <String>['نص'],
      'createdAt': DateTime(2026, 11, 25).toIso8601String(),
      'updatedAt': DateTime(2026, 11, 25).toIso8601String(),
    });
    expect(legacy.effectiveSourceImagePaths, ['only.jpg']);
    expect(legacy.imageFilters, isNull);
  });
}
