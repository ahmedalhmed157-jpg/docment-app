import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/smart_search.dart';

SavedOcrDocument _document() {
  return SavedOcrDocument(
    id: 'doc',
    title: 'OCR 25/11/2026',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['حليب 2 × 1500\nالإجمالي 3000'],
    receiptData: <String, dynamic>{
      'is_receipt': true,
      'currency': 'د.ع',
      'total': 3000,
      'items': [
        <String, dynamic>{
          'name': 'حليب',
          'quantity': 2,
          'unit_price': 1500,
          'line_total': 3000,
        },
      ],
    },
    smartData: <String, dynamic>{
      'store': 'متجر النموذج',
      'summary': 'مشتريات ألبان',
      'purchase_date': '2026-11-25',
    },
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
  );
}

void main() {
  final document = _document();

  test('finds documents by store, item, summary and OCR text', () {
    expect(SmartSearch.matches(document, 'متجر النموذج'), isTrue);
    expect(SmartSearch.matches(document, 'حليب'), isTrue);
    expect(SmartSearch.matches(document, 'ألبان'), isTrue);
    expect(SmartSearch.matches(document, 'الإجمالي'), isTrue);
  });

  test('finds amounts written with Arabic-Indic digits', () {
    expect(SmartSearch.matches(document, '٣٠٠٠'), isTrue);
    final match = SmartSearch.find(<SavedOcrDocument>[document], '3000').single;
    expect(match.fields, contains(SmartSearchField.amount));
  });

  test('finds dates and keeps the matched field for the UI', () {
    final match = SmartSearch.find(<SavedOcrDocument>[
      document,
    ], '25/11/2026').single;
    expect(match.fields, contains(SmartSearchField.date));
    expect(match.fields, contains(SmartSearchField.title));
  });

  test('returns nothing for unrelated or empty queries', () {
    expect(SmartSearch.find(<SavedOcrDocument>[document], ''), isEmpty);
    expect(SmartSearch.matches(document, 'تفاح'), isFalse);
  });

  test('skips documents in the trash', () {
    final trashed = document.copyWith(isDeleted: true);
    expect(SmartSearch.matches(trashed, 'حليب'), isFalse);
  });
}
