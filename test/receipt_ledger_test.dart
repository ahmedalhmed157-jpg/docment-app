import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/receipt_ledger.dart';

SavedOcrDocument _receipt({
  required String id,
  required DateTime date,
  required double unitPrice,
  double total = 3000,
  bool isDeleted = false,
}) {
  return SavedOcrDocument(
    id: id,
    title: 'وصل $id',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['حليب 2 × 1500'],
    receiptData: <String, dynamic>{
      'is_receipt': true,
      'currency': 'د.ع',
      'store': 'متجر النموذج',
      'items': [
        <String, dynamic>{
          'name': 'حليب',
          'quantity': 2,
          'unit_price': unitPrice,
          'line_total': unitPrice * 2,
        },
      ],
      'total': total,
    },
    smartData: <String, dynamic>{
      'purchase_date': date.toIso8601String(),
      'store': 'متجر النموذج',
    },
    createdAt: date,
    updatedAt: date,
    isDeleted: isDeleted,
  );
}

void main() {
  test(
    'builds a ledger, currency totals and price history from saved receipts',
    () {
      final ledger = ReceiptLedger.fromDocuments([
        _receipt(
          id: 'old',
          date: DateTime(2026, 10, 1),
          unitPrice: 1300,
          total: 2600,
        ),
        _receipt(id: 'new', date: DateTime(2026, 11, 25), unitPrice: 1500),
      ]);

      expect(ledger.receipts.length, 2);
      expect(ledger.receipts.first.document.id, 'new');
      expect(ledger.receipts.first.store, 'متجر النموذج');
      expect(ledger.totalFor('د.ع'), 5600);
      expect(ledger.primaryCurrency(), 'د.ع');

      final history = ledger.historyFor('الحليب');
      expect(history, isNotNull);
      expect(history!.points.length, 2);
      expect(history.points.first.unitPrice, 1300);
      expect(history.latestChange!.increased, isTrue);
      expect(history.latestChange!.difference, 200);
      expect(history.latestChange!.percentage, closeTo(15.38, 0.01));
    },
  );

  test('does not invent a unit price for text-only receipts', () {
    final document = SavedOcrDocument(
      id: 'text',
      title: 'وصل نصي',
      source: 'ocr',
      imagePaths: const <String>[],
      extractedTexts: const <String>['حليب 3 750 2250\nالإجمالي 2250'],
      createdAt: DateTime(2026, 11, 25),
      updatedAt: DateTime(2026, 11, 25),
    );

    final ledger = ReceiptLedger.fromDocuments([document]);

    expect(ledger.receipts, hasLength(1));
    expect(ledger.receipts.single.lines.single.unitPrice, isNull);
    expect(ledger.priceHistories, isEmpty);
  });

  test('ignores receipts moved to trash', () {
    final ledger = ReceiptLedger.fromDocuments([
      _receipt(
        id: 'trashed',
        date: DateTime(2026, 11, 25),
        unitPrice: 1500,
        isDeleted: true,
      ),
    ]);
    expect(ledger.receipts, isEmpty);
    expect(ledger.priceHistories, isEmpty);
  });

  test('a single purchase has history but no price change', () {
    final ledger = ReceiptLedger.fromDocuments([
      _receipt(id: 'one', date: DateTime(2026, 11, 25), unitPrice: 1500),
    ]);
    final history = ledger.historyFor('حليب');
    expect(history, isNotNull);
    expect(history!.latestChange, isNull);
  });

  test(
    'recomputes a wrong printed line total from quantity and unit price',
    () {
      final document = SavedOcrDocument(
        id: 'conflict',
        title: 'وصل بمجموع خاطئ',
        source: 'ocr',
        imagePaths: const <String>[],
        extractedTexts: const <String>['حليب 2 × 1500'],
        receiptData: <String, dynamic>{
          'is_receipt': true,
          'currency': 'د.ع',
          'items': [
            <String, dynamic>{
              'name': 'حليب',
              'quantity': 2,
              'unit_price': 1500,
              'line_total': 900,
            },
          ],
          'total': 3000,
        },
        smartData: <String, dynamic>{
          'purchase_date': '2026-11-25',
          'store': 'متجر النموذج',
        },
        createdAt: DateTime(2026, 11, 25),
        updatedAt: DateTime(2026, 11, 25),
      );

      final ledger = ReceiptLedger.fromDocuments([document]);

      expect(ledger.receipts.single.lines.single.lineTotal, 3000);
      expect(ledger.totalFor('د.ع'), 3000);
      expect(ledger.historyFor('حليب')!.points.single.unitPrice, 1500);
    },
  );
}
