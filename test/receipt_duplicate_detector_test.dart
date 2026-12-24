import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/ai_receipt_parser.dart';
import 'package:ocr_app/features/finance/receipt_duplicate_detector.dart';

Map<String, dynamic> _data({double total = 3000}) => <String, dynamic>{
  'is_receipt': true,
  'currency': 'د.ع',
  'total': total,
  'items': [
    <String, dynamic>{
      'name': 'حليب',
      'quantity': 2,
      'unit_price': 1500,
      'line_total': 3000,
    },
  ],
};

SavedOcrDocument _saved({
  required String id,
  double total = 3000,
  bool isDeleted = false,
}) {
  return SavedOcrDocument(
    id: id,
    title: 'وصل قديم',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['حليب 2 × 1500'],
    receiptData: _data(total: total),
    smartData: <String, dynamic>{
      'store': 'متجر النموذج',
      'purchase_date': '2026-11-25',
    },
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
    isDeleted: isDeleted,
  );
}

Uint8List _photo({required int width, required int height}) {
  final image = img.Image(width: width, height: height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final tone = x > width ~/ 2 ? 250 : 25;
      image.setPixel(x, y, img.ColorRgb8(tone, tone, tone));
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 80));
}

void main() {
  test('fingerprint ignores item order but changes with totals', () {
    final first = ReceiptDuplicateDetector.fingerprint(
      store: 'متجر النموذج',
      purchaseDate: DateTime(2026, 11, 25),
      total: 3000,
      currency: 'د.ع',
      itemNames: const ['حليب', 'خبز'],
    );
    final reordered = ReceiptDuplicateDetector.fingerprint(
      store: 'متجر النموذج',
      purchaseDate: DateTime(2026, 11, 25),
      total: 3000,
      currency: 'د.ع',
      itemNames: const ['خبز', 'حليب'],
    );
    final different = ReceiptDuplicateDetector.fingerprint(
      store: 'متجر النموذج',
      purchaseDate: DateTime(2026, 11, 25),
      total: 3500,
      currency: 'د.ع',
      itemNames: const ['حليب', 'خبز'],
    );

    expect(first, reordered);
    expect(first, isNot(different));
  });

  test('image hash survives resize and recompression', () async {
    final original = await ReceiptDuplicateDetector.imageHash(
      _photo(width: 120, height: 90),
    );
    final resized = await ReceiptDuplicateDetector.imageHash(
      _photo(width: 600, height: 450),
    );

    expect(original, hasLength(64));
    expect(
      ReceiptDuplicateDetector.imageDistance(original!, resized!),
      lessThanOrEqualTo(8),
    );
  });

  test('detects an already saved receipt and skips trashed ones', () {
    final smart = <String, dynamic>{
      'store': 'متجر النموذج',
      'purchase_date': '2026-11-25',
    };
    final existing = <SavedOcrDocument>[_saved(id: 'old')];

    final match = ReceiptDuplicateDetector.findForData(
      smartData: smart,
      receiptData: _data(),
      report: AiReceiptParser.parse(_data()),
      existing: existing,
    );
    expect(match, isNotNull);
    expect(match!.existing.id, 'old');
    expect(match.evidence, contains(DuplicateEvidence.fingerprint));

    final different = ReceiptDuplicateDetector.findForData(
      smartData: smart,
      receiptData: _data(total: 9000),
      report: AiReceiptParser.parse(_data(total: 9000)),
      existing: existing,
    );
    expect(different, isNull);

    expect(
      ReceiptDuplicateDetector.findForData(
        smartData: smart,
        receiptData: _data(),
        report: AiReceiptParser.parse(_data()),
        existing: [_saved(id: 'trashed', isDeleted: true)],
      ),
      isNull,
    );
  });
}
