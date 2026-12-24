import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/finance/ai_receipt_parser.dart';
import 'package:ocr_app/features/finance/financial_calculator.dart';

Map<String, dynamic> _receipt({
  required List<dynamic> items,
  Object? total,
  Object? subtotal,
  Object? tax,
  Object? discount,
  Object? change,
  Object? currency,
  Map<String, dynamic> extra = const <String, dynamic>{},
}) {
  return <String, dynamic>{
    'is_receipt': true,
    'currency': currency,
    'items': items,
    'subtotal': subtotal,
    'tax': tax,
    'discount': discount,
    'total': total,
    'change': change,
    ...extra,
  };
}

Map<String, dynamic> _item(
  String name, {
  Object? quantity,
  Object? unitPrice,
  Object? lineTotal,
}) {
  return <String, dynamic>{
    'name': name,
    'quantity': quantity,
    'unit_price': unitPrice,
    'line_total': lineTotal,
  };
}

void main() {
  group('AiReceiptParser.parse', () {
    test('multiplies quantity by unit price and sums the line totals', () {
      final report = AiReceiptParser.parse(
        _receipt(
          currency: 'SAR',
          items: <dynamic>[
            _item('قلم', quantity: 2, unitPrice: 500, lineTotal: 1000),
            _item('دفتر', quantity: 3, unitPrice: 1000, lineTotal: 3000),
          ],
          total: 4000,
        ),
      );

      expect(report.isFinancial, isTrue);
      expect(report.entries, hasLength(2));
      expect(report.itemTotal, 4000);
      expect(report.declaredTotal, 4000);
      expect(report.total, 4000);
      expect(report.matchesDeclaration, isTrue);
      expect(report.currency, 'SAR');
      expect(report.entries.first.value, 1000);
      expect(report.entries.first.expression, '2 × 500');
      expect(report.entries.last.value, 3000);
      expect(report.entries.last.expression, '3 × 1000');
    });

    test(
      'recomputes the line total in Dart even if Gemini returns a wrong one',
      () {
        final report = AiReceiptParser.parse(
          _receipt(
            items: <dynamic>[
              _item('قهوة', quantity: 2, unitPrice: 500, lineTotal: 500),
            ],
          ),
        );

        expect(report.itemTotal, 1000);
        expect(report.entries.single.value, 1000);
      },
    );

    test('ignores receipt metadata and counts only purchased products', () {
      final report = AiReceiptParser.parse(
        _receipt(
          items: <dynamic>[
            _item('حليب', quantity: 2, unitPrice: 750, lineTotal: 1500),
            _item('خبز', quantity: 1, unitPrice: 500, lineTotal: 500),
          ],
          total: 2000,
          extra: <String, dynamic>{
            'receipt_number': 1025,
            'invoice_no': 'INV-99',
            'date': '2026-11-17',
            'time': '22:15',
            'phone': '0501234567',
            'address': 'الرياض',
            'barcode': '123456789012',
            'card_number': '4111111111111111',
            'cashier': 'أحمد',
            'table_number': 7,
            'page_number': 1,
          },
        ),
      );

      expect(report.entries.map((entry) => entry.label).toList(), <String>[
        'حليب',
        'خبز',
      ]);
      expect(
        report.entries.any(
          (entry) =>
              entry.label.contains('وصل') ||
              entry.label.contains('رقم') ||
              entry.label.contains('تاريخ'),
        ),
        isFalse,
      );
      expect(report.itemTotal, 2000);
      expect(report.declaredTotal, 2000);
    });

    test('uses the printed line total when no unit price is available', () {
      final report = AiReceiptParser.parse(
        _receipt(
          items: <dynamic>[_item('خدمة تنظيف', quantity: 1, lineTotal: 12000)],
        ),
      );

      expect(report.itemTotal, 12000);
      expect(report.entries.single.expression, isNull);
    });

    test('reads Arabic-Indic digits and currency symbols from strings', () {
      final report = AiReceiptParser.parse(
        _receipt(
          currency: 'ر.س',
          items: <dynamic>[
            _item(
              'تمر',
              quantity: '٢',
              unitPrice: '٥٠٠ ر.س',
              lineTotal: '١٠٠٠',
            ),
          ],
          total: '١٠٠٠',
        ),
      );

      expect(report.itemTotal, 1000);
      expect(report.declaredTotal, 1000);
      expect(report.currency, 'ر.س');
      expect(report.entries.single.expression, '2 × 500');
    });

    test(
      'combines subtotal, tax, discount and change in the computed total',
      () {
        final report = AiReceiptParser.parse(
          _receipt(
            items: <dynamic>[
              _item('طعام', quantity: 1, unitPrice: 1000, lineTotal: 1000),
            ],
            subtotal: 1000,
            tax: 150,
            discount: 50,
            change: 100,
          ),
        );

        expect(report.subtotal, 1000);
        expect(report.tax, 150);
        expect(report.discount, 50);
        expect(report.change, 100);
        expect(report.declaredTotal, isNull);
        expect(report.computedTotal, 1100);
        expect(report.total, 1100);
      },
    );

    test('returns an empty report for a non-receipt image', () {
      final report = AiReceiptParser.parse(<String, dynamic>{
        'is_receipt': false,
        'text': 'نص عادي',
        'items': <dynamic>[_item('رقم الوصل', quantity: 1, unitPrice: 1025)],
      });

      expect(report.hasValues, isFalse);
      expect(report.entries, isEmpty);
    });
  });

  group('AiReceiptParser.parseAll', () {
    test('joins items and keeps the last printed total', () {
      final report = AiReceiptParser.parseAll(<Map<String, dynamic>>[
        _receipt(
          items: <dynamic>[
            _item('صفحة ١', quantity: 1, unitPrice: 100, lineTotal: 100),
          ],
          total: 100,
        ),
        _receipt(
          currency: 'SAR',
          items: <dynamic>[
            _item('صفحة ٢', quantity: 2, unitPrice: 200, lineTotal: 400),
          ],
          total: 500,
        ),
      ]);

      expect(report.entries, hasLength(2));
      expect(report.itemTotal, 500);
      expect(report.declaredTotal, 500);
      expect(report.currency, 'SAR');
    });

    test('ignores non-receipt pages', () {
      final report = AiReceiptParser.parseAll(<Map<String, dynamic>>[
        <String, dynamic>{'is_receipt': false, 'items': <dynamic>[]},
        _receipt(
          items: <dynamic>[
            _item('سلعة', quantity: 1, unitPrice: 250, lineTotal: 250),
          ],
        ),
      ]);

      expect(report.entries, hasLength(1));
      expect(report.itemTotal, 250);
    });
  });

  group('FinancialCalculator.parseAmount', () {
    test(
      'accepts native numbers, Arabic digits and human-formatted strings',
      () {
        expect(FinancialCalculator.parseAmount(1500), 1500);
        expect(FinancialCalculator.parseAmount('1,250.50'), 1250.5);
        expect(FinancialCalculator.parseAmount('٥٠٠ د.ع'), 500);
        expect(FinancialCalculator.parseAmount(true), isNull);
        expect(FinancialCalculator.parseAmount('abc'), isNull);
        expect(FinancialCalculator.parseAmount(null), isNull);
      },
    );
  });
}
