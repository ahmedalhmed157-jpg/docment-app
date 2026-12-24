import 'financial_calculator.dart';

/// Converts the structured receipt returned by Gemini inside the OCR request
/// into the [FinancialReport] the UI already renders.
///
/// Only known keys are read, so receipt/invoice numbers, dates, phones,
/// barcodes, card numbers and other metadata cannot become line items even if
/// the model still emits them. Every line total is recomputed in Dart from
/// `quantity × unit_price`; the model's `line_total` is used only when a unit
/// price was not printed.
class AiReceiptParser {
  AiReceiptParser._();

  static FinancialReport parse(Map<String, dynamic> data) {
    if (data['is_receipt'] != true) return FinancialReport.empty;

    final entries = <FinancialEntry>[];
    var itemTotal = 0.0;
    final items = data['items'];

    if (items is List) {
      for (final rawItem in items) {
        if (rawItem is! Map) continue;
        final item = Map<String, dynamic>.from(rawItem);
        final name = (item['name'] as String?)?.trim();
        if (name == null || name.isEmpty) continue;

        final quantity = FinancialCalculator.parseAmount(item['quantity']) ?? 1;
        // A quantity of 0 or a negative value is a data-entry error, not a
        // discount: keep the arithmetic at one unit rather than dropping the
        // product entirely.
        final effectiveQuantity = quantity > 0 ? quantity : 1.0;
        final unitPrice = FinancialCalculator.parseAmount(item['unit_price']);
        final printedTotal = FinancialCalculator.parseAmount(
          item['line_total'],
        );
        final lineTotal = unitPrice == null
            ? printedTotal
            : effectiveQuantity * unitPrice;
        if (lineTotal == null || lineTotal == 0) continue;
        entries.add(
          FinancialEntry(
            label: name,
            value: lineTotal.abs(),
            type: FinancialEntryType.item,
            expression: unitPrice == null
                ? null
                : '${formatMoney(effectiveQuantity)} × ${formatMoney(unitPrice)}',
          ),
        );
        itemTotal += lineTotal.abs();
      }
    }

    final subtotal = FinancialCalculator.parseAmount(data['subtotal']) ?? 0;
    final tax = FinancialCalculator.parseAmount(data['tax']) ?? 0;
    final discount = FinancialCalculator.parseAmount(data['discount']) ?? 0;
    final declaredTotal = FinancialCalculator.parseAmount(data['total']);
    final change = FinancialCalculator.parseAmount(data['change']);
    final rawCurrency = (data['currency'] as String?)?.trim();
    final currency = rawCurrency == null || rawCurrency.isEmpty
        ? null
        : rawCurrency;

    final isFinancial =
        entries.isNotEmpty ||
        declaredTotal != null ||
        subtotal > 0 ||
        tax > 0 ||
        discount > 0 ||
        change != null;
    if (!isFinancial) return FinancialReport.empty;

    return FinancialReport(
      entries: List<FinancialEntry>.unmodifiable(entries),
      itemTotal: itemTotal,
      subtotal: subtotal,
      declaredTotal: declaredTotal,
      tax: tax,
      discount: discount,
      change: change,
      currency: currency,
      isFinancial: true,
    );
  }

  /// Combines the receipts found across the pages of one document. Items are
  /// concatenated; summary fields use the last page that actually printed
  /// them, so a total repeated on several pages is not counted twice.
  static FinancialReport parseAll(Iterable<Map<String, dynamic>> receipts) {
    final documents = receipts
        .where((receipt) => receipt['is_receipt'] == true)
        .toList(growable: false);
    if (documents.isEmpty) return FinancialReport.empty;
    if (documents.length == 1) return parse(documents.first);

    final items = <dynamic>[];
    Object? currency;
    Object? subtotal;
    Object? tax;
    Object? discount;
    Object? total;
    Object? change;

    for (final document in documents) {
      final documentItems = document['items'];
      if (documentItems is List) items.addAll(documentItems);
      currency = _lastDefined(currency, document['currency']);
      subtotal = _lastDefined(subtotal, document['subtotal']);
      tax = _lastDefined(tax, document['tax']);
      discount = _lastDefined(discount, document['discount']);
      total = _lastDefined(total, document['total']);
      change = _lastDefined(change, document['change']);
    }

    return parse(<String, dynamic>{
      'is_receipt': true,
      'currency': currency,
      'items': items,
      'subtotal': subtotal,
      'tax': tax,
      'discount': discount,
      'total': total,
      'change': change,
    });
  }

  static Object? _lastDefined(Object? previous, Object? candidate) {
    if (candidate == null) return previous;
    if (candidate is String && candidate.trim().isEmpty) return previous;
    return candidate;
  }
}
