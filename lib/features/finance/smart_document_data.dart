import 'financial_calculator.dart';

/// A date the model found that matters to the user (warranty, due invoice…).
/// An unreadable date is dropped rather than shown as a wrong reminder.
class SmartDocumentDate {
  final String label;
  final DateTime date;

  const SmartDocumentDate({required this.label, required this.date});

  Map<String, dynamic> toJson() => <String, dynamic>{
    'label': label,
    'date': date.toIso8601String(),
  };
}

/// Document-level information extracted alongside the OCR text.
///
/// Every field is optional: older documents and models that ignore the new
/// JSON keys simply produce [empty]. Values are treated as untrusted model
/// output, so dates are validated and strings are trimmed before use.
class SmartDocumentData {
  final String? store;
  final DateTime? purchaseDate;
  final String? summary;
  final List<String> uncertainFields;
  final List<SmartDocumentDate> dates;

  const SmartDocumentData({
    this.store,
    this.purchaseDate,
    this.summary,
    this.uncertainFields = const <String>[],
    this.dates = const <SmartDocumentDate>[],
  });

  static const SmartDocumentData empty = SmartDocumentData();

  bool get isEmpty =>
      store == null &&
      purchaseDate == null &&
      summary == null &&
      uncertainFields.isEmpty &&
      dates.isEmpty;

  bool get hasUncertainFields => uncertainFields.isNotEmpty;

  /// Reads smart metadata from both the dedicated field and the receipt map.
  /// The dedicated field wins, so a later re-extract can correct an old value.
  factory SmartDocumentData.from({
    Map<String, dynamic>? smartData,
    Map<String, dynamic>? receiptData,
  }) {
    final merged = <String, dynamic>{};
    if (receiptData != null) {
      for (final key in const <String>[
        'store',
        'purchase_date',
        'uncertain_fields',
        'important_dates',
        'summary',
      ]) {
        if (receiptData.containsKey(key)) merged[key] = receiptData[key];
      }
    }
    if (smartData != null) merged.addAll(smartData);
    if (merged.isEmpty) return empty;

    return SmartDocumentData(
      store: _string(merged['store']),
      purchaseDate: parseDate(merged['purchase_date']),
      summary: _string(merged['summary']),
      uncertainFields: _stringList(merged['uncertain_fields']),
      dates: _dateList(merged['important_dates']),
    );
  }

  factory SmartDocumentData.fromMap(Object? raw) {
    if (raw is! Map) return empty;
    return SmartDocumentData.from(smartData: Map<String, dynamic>.from(raw));
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'store': store,
    'purchase_date': purchaseDate?.toIso8601String(),
    'summary': summary,
    'uncertain_fields': uncertainFields,
    'important_dates': dates.map((date) => date.toJson()).toList(),
  };

  /// Parses the date formats commonly printed on Arabic and English receipts.
  /// Arabic-Indic, Extended Arabic-Indic and decimal separators are accepted.
  static DateTime? parseDate(Object? value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is! String) return null;

    final raw = FinancialCalculator.normalize(value).trim();
    if (raw.isEmpty) return null;

    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso;

    final parts = RegExp(r'^(\d{1,4})[./-](\d{1,2})[./-](\d{1,4})$')
        .firstMatch(raw);
    if (parts == null) return null;

    final first = int.tryParse(parts.group(1)!);
    final second = int.tryParse(parts.group(2)!);
    final third = int.tryParse(parts.group(3)!);
    if (first == null || second == null || third == null) return null;

    // Four digits in the first group means YYYY-MM-DD; otherwise receipts use
    // the local day/month/year order.
    final year = parts.group(1)!.length == 4 ? first : third;
    final month = second;
    final day = parts.group(1)!.length == 4 ? third : first;
    return _safeDate(year, month, day);
  }

  static DateTime? _safeDate(int year, int month, int day) {
    final normalizedYear = year < 100 ? 2000 + year : year;
    if (normalizedYear < 1900 || normalizedYear > 2200) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    try {
      final date = DateTime(normalizedYear, month, day);
      if (date.month != month || date.day != day) return null;
      return date;
    } catch (_) {
      return null;
    }
  }

  static String? _string(Object? value) {
    if (value is! String) return null;
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == 'null') return null;
    return trimmed;
  }

  static List<String> _stringList(Object? value) {
    if (value is! List) return const <String>[];
    final fields = <String>[];
    for (final item in value) {
      final text = item is String
          ? item
          : item is Map
          ? _string(item['field'] ?? item['name'] ?? item['label'])
          : null;
      if (text == null || text.isEmpty) continue;
      if (!fields.contains(text)) fields.add(text);
    }
    return List<String>.unmodifiable(fields);
  }

  static List<SmartDocumentDate> _dateList(Object? value) {
    if (value is! List) return const <SmartDocumentDate>[];
    final dates = <SmartDocumentDate>[];
    for (final item in value) {
      if (item is! Map) continue;
      final date = parseDate(item['date']);
      if (date == null) continue;
      dates.add(
        SmartDocumentDate(label: _string(item['label']) ?? '', date: date),
      );
    }
    dates.sort((a, b) => a.date.compareTo(b.date));
    return List<SmartDocumentDate>.unmodifiable(dates);
  }
}

/// Normalises product and seller names so "الحليب", "حليب" and "Al-Halib"
/// style variants do not create separate price histories.
String normalizeDocumentName(String value) {
  final withoutDiacritics = value
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '')
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .toLowerCase()
      .trim();
  final cleaned = withoutDiacritics.replaceAll(
    RegExp(r'[^a-z0-9\u0600-\u06ff\s]'),
    '',
  );
  final withoutArticle = cleaned.replaceFirst(RegExp(r'^ال\s*'), '');
  return withoutArticle.replaceAll(RegExp(r'\s+'), ' ');
}
