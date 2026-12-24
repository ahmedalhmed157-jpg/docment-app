import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/ai_receipt_parser.dart';
import 'package:ocr_app/features/finance/receipt_duplicate_detector.dart';
import 'package:ocr_app/features/finance/receipt_ledger.dart';
import 'package:ocr_app/features/finance/reminder.dart';
import 'package:ocr_app/features/finance/smart_search.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedOcrDocument _lockedReceipt() {
  return SavedOcrDocument(
    id: 'locked',
    title: 'وصل سري',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: const <String>['حليب 2 × 1500'],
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
      'store': 'متجر سري',
      'purchase_date': '2026-11-25',
      'important_dates': [
        {'label': 'ضمان', 'date': '2027-11-25'},
      ],
    },
    createdAt: DateTime(2026, 11, 25),
    updatedAt: DateTime(2026, 11, 25),
    lockCodeHash: 'locked-hash',
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('locked receipts are excluded from the ledger', () {
    final ledger = ReceiptLedger.fromDocuments([_lockedReceipt()]);
    expect(ledger.receipts, isEmpty);
    expect(ledger.priceHistories, isEmpty);
  });

  test('locked receipts cannot be found by smart search', () {
    final document = _lockedReceipt();
    expect(SmartSearch.matches(document, 'متجر سري'), isFalse);
    expect(SmartSearch.matches(document, 'حليب'), isFalse);
    expect(SmartSearch.matches(document, '3000'), isFalse);
  });

  test('locked receipts are not used as duplicate matches', () {
    final data = _lockedReceipt().receiptData!;
    final match = ReceiptDuplicateDetector.findForData(
      smartData: _lockedReceipt().smartData,
      receiptData: data,
      report: AiReceiptParser.parse(data),
      existing: [_lockedReceipt()],
    );
    expect(match, isNull);
  });

  test('locked receipts do not create extracted reminders', () async {
    final reminders = await ReminderStore().syncExtracted([_lockedReceipt()]);
    expect(reminders, isEmpty);
  });
}
