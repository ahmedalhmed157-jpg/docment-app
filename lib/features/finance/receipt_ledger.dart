import '../document_history/data/saved_ocr_document.dart';
import 'ai_receipt_parser.dart';
import 'financial_calculator.dart';
import 'smart_document_data.dart';

/// One purchased product line. [unitPrice] is null when the receipt printed
/// only a line total, so the product can still appear in the ledger but not in
/// price history (guessing a unit price would produce false price alerts).
class ReceiptLine {
  final String name;
  final String key;
  final double quantity;
  final double? unitPrice;
  final double lineTotal;

  const ReceiptLine({
    required this.name,
    required this.key,
    required this.quantity,
    required this.unitPrice,
    required this.lineTotal,
  });
}

class ReceiptRecord {
  final SavedOcrDocument document;
  final FinancialReport report;
  final SmartDocumentData smart;
  final List<ReceiptLine> lines;
  final DateTime effectiveDate;

  const ReceiptRecord({
    required this.document,
    required this.report,
    required this.smart,
    required this.lines,
    required this.effectiveDate,
  });

  String get store => smart.store ?? document.title;
  double get total => report.total;
  String? get currency => report.currency;

  bool matchesCurrency(String other) =>
      (currency ?? '') == other || (currency == null && other.isEmpty);
}

class PricePoint {
  final DateTime date;
  final double unitPrice;
  final String documentId;
  final String documentTitle;

  const PricePoint({
    required this.date,
    required this.unitPrice,
    required this.documentId,
    required this.documentTitle,
  });
}

class PriceChange {
  final double from;
  final double to;
  final DateTime previousDate;
  final DateTime currentDate;

  const PriceChange({
    required this.from,
    required this.to,
    required this.previousDate,
    required this.currentDate,
  });

  bool get increased => to > from;
  double get difference => to - from;

  /// Percentage change. A zero or missing previous price has no meaningful
  /// percentage, so callers should check [hasPercentage] first.
  bool get hasPercentage => from > 0;
  double get percentage => from > 0 ? difference / from * 100 : 0;
}

class PriceHistory {
  final String key;
  final String displayName;
  final List<PricePoint> points;

  const PriceHistory({
    required this.key,
    required this.displayName,
    required this.points,
  });

  PriceChange? get latestChange {
    if (points.length < 2) return null;
    final previous = points[points.length - 2];
    final current = points.last;
    if (previous.unitPrice == current.unitPrice) return null;
    return PriceChange(
      from: previous.unitPrice,
      to: current.unitPrice,
      previousDate: previous.date,
      currentDate: current.date,
    );
  }
}

/// Read-only intelligence layer over documents the app already stores. It
/// deliberately owns no storage: receipts, prices, totals and searches are
/// derived again from history so deleted or edited documents stay consistent.
class ReceiptLedger {
  final List<ReceiptRecord> receipts;
  final Map<String, PriceHistory> priceHistories;

  const ReceiptLedger({required this.receipts, required this.priceHistories});

  factory ReceiptLedger.fromDocuments(Iterable<SavedOcrDocument> documents) {
    final receipts = <ReceiptRecord>[];
    for (final document in documents) {
      // Locked documents keep their financial details private even from
      // derived views; only the dedicated unlock flow can reveal them.
      if (document.isDeleted || document.isLocked) continue;
      final report = document.receiptData != null
          ? AiReceiptParser.parse(document.receiptData!)
          : FinancialCalculator.analyze(document.combinedText);
      if (!report.isFinancial) continue;

      final smart = SmartDocumentData.from(
        smartData: document.smartData,
        receiptData: document.receiptData,
      );
      receipts.add(
        ReceiptRecord(
          document: document,
          report: report,
          smart: smart,
          lines: _readLines(document, report),
          effectiveDate: smart.purchaseDate ?? document.createdAt,
        ),
      );
    }
    receipts.sort((a, b) => b.effectiveDate.compareTo(a.effectiveDate));

    final histories = <String, PriceHistory>{};
    final chronological = receipts.reversed;
    for (final receipt in chronological) {
      for (final line in receipt.lines) {
        final unitPrice = line.unitPrice;
        if (unitPrice == null || unitPrice <= 0 || line.key.isEmpty) continue;
        final history = histories.putIfAbsent(
          line.key,
          () => PriceHistory(
            key: line.key,
            displayName: line.name,
            points: const <PricePoint>[],
          ),
        );
        final points = List<PricePoint>.of(history.points)
          ..add(
            PricePoint(
              date: receipt.effectiveDate,
              unitPrice: unitPrice,
              documentId: receipt.document.id,
              documentTitle: receipt.document.title,
            ),
          );
        histories[line.key] = PriceHistory(
          key: history.key,
          displayName: line.name,
          points: List<PricePoint>.unmodifiable(points),
        );
      }
    }
    return ReceiptLedger(
      receipts: List<ReceiptRecord>.unmodifiable(receipts),
      priceHistories: Map<String, PriceHistory>.unmodifiable(histories),
    );
  }

  static List<ReceiptLine> _readLines(
    SavedOcrDocument document,
    FinancialReport report,
  ) {
    final lines = <ReceiptLine>[];
    final items = document.receiptData?['items'];
    if (items is List) {
      for (final item in items) {
        if (item is! Map) continue;
        final name = (item['name'] as String?)?.trim() ?? '';
        if (name.isEmpty) continue;
        final key = normalizeDocumentName(name);
        if (key.isEmpty) continue;
        // Keep the ledger in step with AiReceiptParser: a printed unit price
        // wins over the model's line_total, which may be a misread value.
        final quantity = FinancialCalculator.parseAmount(item['quantity']) ?? 1;
        final effectiveQuantity = quantity > 0 ? quantity : 1.0;
        final unitPrice = FinancialCalculator.parseAmount(item['unit_price']);
        final printedTotal =
            FinancialCalculator.parseAmount(item['line_total']) ?? 0;
        final lineTotal = unitPrice == null
            ? printedTotal
            : effectiveQuantity * unitPrice;
        lines.add(
          ReceiptLine(
            name: name,
            key: key,
            quantity: effectiveQuantity,
            unitPrice: unitPrice,
            lineTotal: lineTotal.abs(),
          ),
        );
      }
    }
    if (lines.isNotEmpty) return List<ReceiptLine>.unmodifiable(lines);

    // Text-only fallback: the amount is a line total, never a guessed unit price.
    for (final entry in report.entries) {
      if (entry.type != FinancialEntryType.item) continue;
      final key = normalizeDocumentName(entry.label);
      if (key.isEmpty) continue;
      lines.add(
        ReceiptLine(
          name: entry.label,
          key: key,
          quantity: 1,
          unitPrice: null,
          lineTotal: entry.value,
        ),
      );
    }
    return List<ReceiptLine>.unmodifiable(lines);
  }

  Map<String, double> totalsByCurrency() {
    final totals = <String, double>{};
    for (final receipt in receipts) {
      final currency = receipt.currency ?? '';
      totals[currency] = (totals[currency] ?? 0) + receipt.total;
    }
    return Map<String, double>.unmodifiable(totals);
  }

  /// The currency used by most receipts. Ties keep the first one encountered,
  /// which is the most recent because [receipts] is date-ordered.
  String? primaryCurrency() {
    final counts = <String, int>{};
    for (final receipt in receipts) {
      final currency = receipt.currency ?? '';
      counts[currency] = (counts[currency] ?? 0) + 1;
    }
    if (counts.isEmpty) return null;
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.first.key;
  }

  double totalFor(String? currency) {
    final key = currency ?? '';
    return totalsByCurrency()[key] ?? 0;
  }

  PriceHistory? historyFor(String name) =>
      priceHistories[normalizeDocumentName(name)];
}
