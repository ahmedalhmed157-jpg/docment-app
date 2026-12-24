import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/finance/financial_calculator.dart';

void main() {
  group('evaluate', () {
    test('applies multiplication before addition', () {
      expect(FinancialCalculator.evaluate('2 + 3 * 4'), 14);
    });

    test('supports parentheses and division', () {
      expect(FinancialCalculator.evaluate('(2 + 3) * 4 / 2'), 10);
    });

    test('supports subtraction and negative numbers', () {
      expect(FinancialCalculator.evaluate('500 - 50 - 25'), 425);
      expect(FinancialCalculator.evaluate('-5 + 20'), 15);
    });

    test('returns null for invalid expressions', () {
      expect(FinancialCalculator.evaluate('10 / 0'), isNull);
      expect(FinancialCalculator.evaluate('abc'), isNull);
      expect(FinancialCalculator.evaluate(''), isNull);
    });
  });

  group('analyze', () {
    test('reads Arabic-Indic digits and multiplication', () {
      final report = FinancialCalculator.analyze(
        'قلم ٢ × ٥٠٠\nدفتر 3 x 1000\nالمجموع ٤٠٠٠',
      );

      expect(report.isFinancial, isTrue);
      expect(report.itemTotal, 4000);
      expect(report.declaredTotal, 4000);
      expect(report.total, 4000);
      expect(report.matchesDeclaration, isTrue);
    });

    test('adds tax and subtracts discounts', () {
      final report = FinancialCalculator.analyze(
        'قلم 1000\nدفتر 500\nضريبة 150\nخصم 50\nالإجمالي 1600',
      );

      expect(report.itemTotal, 1500);
      expect(report.tax, 150);
      expect(report.discount, 50);
      expect(report.computedTotal, 1600);
      expect(report.declaredTotal, 1600);
      expect(report.matchesDeclaration, isTrue);
    });

    test('detects quantity and unit price keywords', () {
      final report = FinancialCalculator.analyze(
        'الكمية: 4 السعر: 250\nالمجموع 1000',
      );

      expect(report.itemTotal, 1000);
      expect(report.total, 1000);
    });

    test('handles subtotal lines without double counting', () {
      final report = FinancialCalculator.analyze(
        'قلم 500\nدفتر 700\nالمجموع الفرعي 1200\nضريبة 120\nالإجمالي 1320',
      );

      expect(report.itemTotal, 1200);
      expect(report.subtotal, 1200);
      expect(report.computedTotal, 1320);
      expect(report.matchesDeclaration, isTrue);
    });

    test('finds the currency symbol', () {
      final report = FinancialCalculator.analyze('المجموع 25,000 د.ع');

      expect(report.currency, 'د.ع');
      expect(report.total, 25000);
      expect(report.isFinancial, isTrue);
    });

    test('ignores dates and phone numbers', () {
      final report = FinancialCalculator.analyze(
        'التاريخ 2026/11/05\nهاتف 07701234567',
      );

      expect(report.isFinancial, isFalse);
      expect(report.entries, isEmpty);
    });

    test('does not add the receipt number to the item total', () {
      final report = FinancialCalculator.analyze('''
رقم الوصل: 1025
التاريخ: 7/11/2026
دفتر 100 ورقة 3 1,500
قلم جاف 5 500
ممحاة 2 750
مسطرة 2 1,000
ملف بلاستيك 4 1,250
حاسبة صغيرة 1 7,500
لاصق ورقي 2 1,000
المجموع الكلي:
''');

      expect(report.itemTotal, 25000);
      expect(report.total, 25000);
      expect(report.entries.length, 7);
      expect(report.entries.any((entry) => entry.value == 1025), isFalse);
    });

    test('ignores English receipt and invoice identifiers', () {
      final receipt = FinancialCalculator.analyze(
        'Receipt No: 1025\nPen 2 500',
      );
      final invoice = FinancialCalculator.analyze(
        'Invoice Number: 2040\nPen 2 500',
      );

      expect(receipt.itemTotal, 1000);
      expect(invoice.itemTotal, 1000);
      expect(receipt.entries.length, 1);
      expect(invoice.entries.length, 1);
    });

    test('requires a finance signal for a lone random number', () {
      final report = FinancialCalculator.analyze('صفحة 7');
      expect(report.isFinancial, isFalse);
    });

    test('two stray numbers without a finance signal are not a receipt', () {
      final report = FinancialCalculator.analyze('صفحة 7\nقسم 9');
      expect(report.isFinancial, isFalse);
    });

    test('reads a simple total with no currency', () {
      final report = FinancialCalculator.analyze('الإجمالي 1250');
      expect(report.isFinancial, isTrue);
      expect(report.total, 1250);
      expect(report.matchesDeclaration, isTrue);
    });

    test('supports division in a receipt line', () {
      final report = FinancialCalculator.analyze(
        'تقسيم الفاتورة 400 / 4\nالإجمالي 100',
      );

      expect(report.itemTotal, 100);
      expect(report.total, 100);
    });

    test('multiplies a quantity next to a unit price without a sign', () {
      final report = FinancialCalculator.analyze('قلم 3 250\nالإجمالي 750');

      expect(report.itemTotal, 750);
      expect(report.total, 750);
      expect(report.entries.first.expression, '3 × 250');
    });

    test('uses the printed line total when it matches quantity × price', () {
      final report = FinancialCalculator.analyze('قلم 3 250 750\nالإجمالي 750');

      expect(report.itemTotal, 750);
      expect(report.matchesDeclaration, isTrue);
    });

    test('handles quantity before or after the keyword', () {
      final before = FinancialCalculator.analyze(
        'السعر 250 العدد 3\nالإجمالي 750',
      );
      final after = FinancialCalculator.analyze(
        'العدد 3 السعر 250\nالإجمالي 750',
      );

      expect(before.itemTotal, 750);
      expect(after.itemTotal, 750);
    });

    test('joins quantity and price printed on separate lines', () {
      final report = FinancialCalculator.analyze(
        'قلم\nالعدد 2\nالسعر 500\nالإجمالي 1000',
      );

      expect(report.itemTotal, 1000);
      expect(report.total, 1000);
    });

    test('reads English piece quantities', () {
      final report = FinancialCalculator.analyze('Coffee 2 pcs 750');

      expect(report.itemTotal, 1500);
      expect(report.entries.first.expression, '2 × 750');
    });

    test('ignores an item code and uses the last quantity and price', () {
      final report = FinancialCalculator.analyze('كود 12345 قلم 2 500');

      expect(report.itemTotal, 1000);
    });

    test('does not multiply a price with a following total', () {
      final report = FinancialCalculator.analyze('قلم 1250 750');

      expect(report.itemTotal, 750);
    });
  });
}
