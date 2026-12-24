import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/document_history/data/saved_ocr_document.dart';
import 'package:ocr_app/features/finance/budget_store.dart';
import 'package:ocr_app/features/finance/budget_summary.dart';
import 'package:ocr_app/features/finance/receipt_ledger.dart';
import 'package:shared_preferences/shared_preferences.dart';

SavedOcrDocument _receipt({
  required String id,
  required DateTime date,
  required double total,
  String currency = 'د.ع',
}) {
  return SavedOcrDocument(
    id: id,
    title: 'وصل $id',
    source: 'ocr',
    imagePaths: const <String>[],
    extractedTexts: <String>['مجموع $total'],
    receiptData: <String, dynamic>{
      'is_receipt': true,
      'currency': currency,
      'store': 'متجر النموذج',
      'total': total,
    },
    smartData: <String, dynamic>{'purchase_date': date.toIso8601String()},
    createdAt: date,
    updatedAt: date,
  );
}

void main() {
  group('BudgetSummary', () {
    test('has no limit and tier 0 when nothing was ever set', () {
      final ledger = ReceiptLedger.fromDocuments(const <SavedOcrDocument>[]);
      final summary = BudgetSummary.compute(ledger: ledger, limit: null);

      expect(summary.hasLimit, isFalse);
      expect(summary.tier, 0);
      expect(summary.fraction, 0);
    });

    test('only counts receipts from the current calendar month', () {
      final now = DateTime(2026, 12, 20);
      final ledger = ReceiptLedger.fromDocuments([
        _receipt(id: 'last-month', date: DateTime(2026, 11, 30), total: 50000),
        _receipt(id: 'this-month-1', date: DateTime(2026, 12, 2), total: 40000),
        _receipt(
          id: 'this-month-2',
          date: DateTime(2026, 12, 18),
          total: 20000,
        ),
      ]);

      final summary = BudgetSummary.compute(
        ledger: ledger,
        limit: 100000,
        now: now,
      );

      // Only the two December receipts should count (60,000), not the
      // November one — a budget resets every month.
      expect(summary.spent, 60000);
      expect(summary.currency, 'د.ع');
      expect(summary.fraction, closeTo(0.6, 0.0001));
      expect(summary.tier, 0);
      expect(summary.isOver, isFalse);
      expect(summary.remaining, 40000);
    });

    test('reaches the 80% tier without being over budget', () {
      final now = DateTime(2026, 12, 20);
      final ledger = ReceiptLedger.fromDocuments([
        _receipt(id: 'a', date: DateTime(2026, 12, 5), total: 85000),
      ]);

      final summary = BudgetSummary.compute(
        ledger: ledger,
        limit: 100000,
        now: now,
      );

      expect(summary.tier, 80);
      expect(summary.isOver, isFalse);
    });

    test('reaches the 100% tier once spending exceeds the limit', () {
      final now = DateTime(2026, 12, 20);
      final ledger = ReceiptLedger.fromDocuments([
        _receipt(id: 'a', date: DateTime(2026, 12, 5), total: 70000),
        _receipt(id: 'b', date: DateTime(2026, 12, 12), total: 45000),
      ]);

      final summary = BudgetSummary.compute(
        ledger: ledger,
        limit: 100000,
        now: now,
      );

      expect(summary.spent, 115000);
      expect(summary.tier, 100);
      expect(summary.isOver, isTrue);
      expect(summary.remaining, -15000);
    });
  });

  group('BudgetStore', () {
    setUp(() {
      SharedPreferences.setMockInitialValues(<String, Object>{});
    });

    test('round-trips a limit and clears it with null', () async {
      final store = BudgetStore();
      expect(await store.getLimit(), isNull);

      await store.setLimit(250000);
      expect(await store.getLimit(), 250000);

      await store.setLimit(null);
      expect(await store.getLimit(), isNull);
    });

    test('ignores a non-positive limit', () async {
      final store = BudgetStore();
      await store.setLimit(0);
      expect(await store.getLimit(), isNull);
    });

    test('alerts once per tier per month, then again on escalation', () async {
      final store = BudgetStore();

      // First time reaching 80% this month: a new alert is due.
      expect(await store.checkAndConsumeNewTier(80, month: '2026-12'), isTrue);
      // Reaching 80% again (e.g. the card reloads): already alerted.
      expect(await store.checkAndConsumeNewTier(80, month: '2026-12'), isFalse);
      // Escalating to 100% in the same month: a new alert is due.
      expect(await store.checkAndConsumeNewTier(100, month: '2026-12'), isTrue);
      // Still over 100%: no repeat alert for the rest of the month.
      expect(
        await store.checkAndConsumeNewTier(100, month: '2026-12'),
        isFalse,
      );
      // A new month starts: 80% is a fresh alert again.
      expect(await store.checkAndConsumeNewTier(80, month: '2027-01'), isTrue);
    });
  });
}
