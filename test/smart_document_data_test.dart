import 'package:flutter_test/flutter_test.dart';
import 'package:ocr_app/features/finance/smart_document_data.dart';

void main() {
  group('SmartDocumentData.parseDate', () {
    test('accepts ISO, local day/month/year and Arabic-Indic digits', () {
      expect(SmartDocumentData.parseDate('2026-11-25'), DateTime(2026, 11, 25));
      expect(SmartDocumentData.parseDate('٢٥/١١/٢٠٢٦'), DateTime(2026, 11, 25));
      expect(SmartDocumentData.parseDate('25-11-26'), DateTime(2026, 11, 25));
    });

    test('rejects impossible or unreadable dates', () {
      expect(SmartDocumentData.parseDate('31/02/2026'), isNull);
      expect(SmartDocumentData.parseDate('2026/13/01'), isNull);
      expect(SmartDocumentData.parseDate('null'), isNull);
      expect(SmartDocumentData.parseDate(42), isNull);
    });
  });

  group('SmartDocumentData.from', () {
    test('reads store, summary, uncertainty and sorted important dates', () {
      final data = SmartDocumentData.from(
        smartData: <String, dynamic>{
          'store': 'متجر النموذج',
          'summary': 'مشتريات بقيمة 3000 د.ع',
          'uncertain_fields': [
            'total',
            {'field': 'store'},
            'total',
          ],
          'important_dates': [
            {'label': 'ضمان', 'date': '2027-11-25'},
            {'label': 'فاتورة', 'date': '2026-12-01'},
            {'label': 'invalid', 'date': 'foo'},
          ],
        },
      );

      expect(data.store, 'متجر النموذج');
      expect(data.summary, 'مشتريات بقيمة 3000 د.ع');
      expect(data.uncertainFields, ['total', 'store']);
      expect(data.dates.map((date) => date.date).toList(), [
        DateTime(2026, 12, 1),
        DateTime(2027, 11, 25),
      ]);
      expect(data.hasUncertainFields, isTrue);
    });

    test('the dedicated field wins over legacy receipt data', () {
      final data = SmartDocumentData.from(
        receiptData: <String, dynamic>{
          'store': 'قديم',
          'purchase_date': '2020-01-01',
        },
        smartData: <String, dynamic>{
          'store': 'جديد',
          'purchase_date': '2026-11-25',
        },
      );

      expect(data.store, 'جديد');
      expect(data.purchaseDate, DateTime(2026, 11, 25));
      expect(data.dates, isEmpty);
    });

    test('old documents without the new keys stay empty', () {
      expect(
        SmartDocumentData.from(receiptData: const {}),
        isA<SmartDocumentData>(),
      );
      expect(SmartDocumentData.from().isEmpty, isTrue);
      expect(SmartDocumentData.fromMap('not a map').isEmpty, isTrue);
    });

    test('round trips through JSON without losing dates', () {
      final original = SmartDocumentData(
        store: 'متجر',
        purchaseDate: DateTime(2026, 11, 25),
        summary: 'ملخص',
        uncertainFields: const ['store'],
        dates: [SmartDocumentDate(label: 'ضمان', date: DateTime(2027, 11, 25))],
      );

      final restored = SmartDocumentData.fromMap(original.toJson());

      expect(restored.store, original.store);
      expect(restored.purchaseDate, original.purchaseDate);
      expect(restored.summary, original.summary);
      expect(restored.uncertainFields, original.uncertainFields);
      expect(restored.dates.single.date, DateTime(2027, 11, 25));
    });
  });

  group('normalizeDocumentName', () {
    test('unifies Arabic variants and punctuation', () {
      expect(normalizeDocumentName('  الحليبُ '), 'حليب');
      expect(normalizeDocumentName('الألبان'), 'البان');
      expect(normalizeDocumentName('Milk-2%'), 'milk2');
    });
  });
}
