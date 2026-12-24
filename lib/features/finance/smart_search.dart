import '../document_history/data/saved_ocr_document.dart';
import 'ai_receipt_parser.dart';
import 'financial_calculator.dart';
import 'smart_document_data.dart';

enum SmartSearchField { title, text, store, summary, item, amount, date }

class SmartSearchMatch {
  final SavedOcrDocument document;
  final List<SmartSearchField> fields;

  const SmartSearchMatch({required this.document, required this.fields});
}

/// Searches documents by the things users actually remember: a store, a
/// product, an amount, a date, or any word in the OCR text. Arabic-Indic
/// digits are normalised, so typing "٣٠٠٠" finds "3000" and vice versa.
class SmartSearch {
  SmartSearch._();

  static List<SmartSearchMatch> find(
    Iterable<SavedOcrDocument> documents,
    String rawQuery,
  ) {
    final query = _normalize(rawQuery).trim();
    if (query.isEmpty) return const <SmartSearchMatch>[];
    final tokens = query
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final matches = <SmartSearchMatch>[];

    for (final document in documents) {
      if (document.isDeleted || document.isLocked) continue;
      final report = document.receiptData != null
          ? AiReceiptParser.parse(document.receiptData!)
          : FinancialCalculator.analyze(document.combinedText);
      final smart = SmartDocumentData.from(
        smartData: document.smartData,
        receiptData: document.receiptData,
      );
      final amounts = <String>[
        if (report.hasValues) formatMoney(report.total),
        if (report.declaredTotal != null) formatMoney(report.declaredTotal!),
        formatMoney(report.itemTotal),
        formatMoney(report.subtotal),
        ...report.entries.map((entry) => formatMoney(entry.value)),
        ..._rawAmounts(document.receiptData),
      ];
      final dates = <String>[
        ..._dateVariants(document.createdAt),
        ..._dateVariants(document.updatedAt),
        if (smart.purchaseDate != null) ..._dateVariants(smart.purchaseDate!),
        ...smart.dates.expand((date) => _dateVariants(date.date)),
      ];

      final fields = <SmartSearchField>[];
      void addIf(SmartSearchField field, String value) {
        final haystack = _normalize(value);
        if (haystack.isEmpty) return;
        if (tokens.every(haystack.contains)) fields.add(field);
      }

      addIf(SmartSearchField.title, document.title);
      addIf(SmartSearchField.text, document.combinedText);
      addIf(SmartSearchField.store, smart.store ?? '');
      addIf(SmartSearchField.summary, smart.summary ?? '');
      addIf(SmartSearchField.item, _itemNames(document).join(' '));
      addIf(SmartSearchField.amount, amounts.join(' '));
      addIf(SmartSearchField.date, dates.join(' '));

      if (fields.isNotEmpty) {
        matches.add(SmartSearchMatch(document: document, fields: fields));
      }
    }
    return matches;
  }

  /// Used by the history page so its existing title/text search gains amounts,
  /// stores and Arabic digit handling without changing its widget structure.
  static bool matches(SavedOcrDocument document, String rawQuery) =>
      find(<SavedOcrDocument>[document], rawQuery).isNotEmpty;

  static String _normalize(String value) =>
      normalizeDocumentName(FinancialCalculator.normalize(value));

  static List<String> _dateVariants(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return <String>[
      '$year-$month-$day',
      '$day/$month/$year',
      '$day-$month-$year',
      '${date.day}/${date.month}/$year',
    ];
  }

  static Iterable<String> _itemNames(SavedOcrDocument document) {
    final items = document.receiptData?['items'];
    if (items is! List) return const <String>[];
    return items
        .whereType<Map>()
        .map((item) => (item['name'] as String?)?.trim() ?? '')
        .where((name) => name.isNotEmpty);
  }

  static Iterable<String> _rawAmounts(Map<String, dynamic>? data) {
    if (data == null) return const <String>[];
    return <String>[
      for (final key in const <String>[
        'total',
        'subtotal',
        'tax',
        'discount',
        'change',
      ])
        if (data[key] != null) data[key].toString(),
    ];
  }
}
