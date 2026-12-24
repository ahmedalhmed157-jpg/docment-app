import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image/image.dart' as img;

import '../document_history/data/saved_ocr_document.dart';
import 'ai_receipt_parser.dart';
import 'financial_calculator.dart';
import 'smart_document_data.dart';

enum DuplicateEvidence { fingerprint, image, metadata }

class DuplicateMatch {
  final SavedOcrDocument existing;
  final List<DuplicateEvidence> evidence;

  const DuplicateMatch({required this.existing, required this.evidence});
}

/// Local-only duplicate detection. The structured fingerprint is the primary
/// signal; an average image hash is a secondary signal because resizing or
/// re-compressing the same photo must still be recognised.
class ReceiptDuplicateDetector {
  ReceiptDuplicateDetector._();

  static String fingerprint({
    required String? store,
    DateTime? purchaseDate,
    double? total,
    String? currency,
    Iterable<String> itemNames = const <String>[],
  }) {
    final nameKeys =
        itemNames
            .map(normalizeDocumentName)
            .where((name) => name.isNotEmpty)
            .toList()
          ..sort();
    final payload = jsonEncode(<Object?>[
      normalizeDocumentName(store ?? ''),
      purchaseDate == null ? null : _dateKey(purchaseDate),
      total == null ? null : (total * 100).round(),
      normalizeDocumentName(currency ?? ''),
      nameKeys,
    ]);
    return sha256.convert(utf8.encode(payload)).toString();
  }

  /// 64-bit grayscale average hash. Different photos of the same paper receipt
  /// usually differ by only a few bits, while unrelated images differ a lot.
  static Future<String?> imageHash(Uint8List bytes) async {
    try {
      final decoded = img.decodeImage(bytes);
      if (decoded == null) return null;
      final small = img.copyResize(decoded, width: 8, height: 8);
      final values = <num>[];
      for (var y = 0; y < 8; y++) {
        for (var x = 0; x < 8; x++) {
          final pixel = small.getPixel(x, y);
          values.add(
            0.299 * pixel.r.toDouble() +
                0.587 * pixel.g.toDouble() +
                0.114 * pixel.b.toDouble(),
          );
        }
      }
      if (values.length != 64) return null;
      final average = values.reduce((a, b) => a + b) / values.length;
      return String.fromCharCodes([
        for (final value in values) value >= average ? 0x31 : 0x30,
      ]);
    } catch (_) {
      return null;
    }
  }

  static int imageDistance(String first, String second) {
    if (first.length != second.length) return 64;
    var distance = 0;
    for (var index = 0; index < first.length; index++) {
      if (first[index] != second[index]) distance++;
    }
    return distance;
  }

  /// Convenience entry point for a freshly extracted OCR result. All values
  /// are re-read from untrusted maps through the same parsers used elsewhere.
  static DuplicateMatch? findForData({
    required Map<String, dynamic>? smartData,
    required Map<String, dynamic>? receiptData,
    required FinancialReport report,
    required Iterable<SavedOcrDocument> existing,
    String? excludeId,
  }) {
    final smart = SmartDocumentData.from(
      smartData: smartData,
      receiptData: receiptData,
    );
    final imageHash = smartData?['image_hash'];
    return find(
      store: smart.store,
      purchaseDate: smart.purchaseDate,
      total: report.hasValues ? report.total : null,
      currency: report.currency,
      itemNames: namesFromReceiptData(receiptData),
      imageHash: imageHash is String ? imageHash : null,
      excludeId: excludeId,
      existing: existing,
    );
  }

  static DuplicateMatch? find({
    required String? store,
    DateTime? purchaseDate,
    double? total,
    String? currency,
    Iterable<String> itemNames = const <String>[],
    String? imageHash,
    String? excludeId,
    required Iterable<SavedOcrDocument> existing,
  }) {
    final candidateFingerprint = fingerprint(
      store: store,
      purchaseDate: purchaseDate,
      total: total,
      currency: currency,
      itemNames: itemNames,
    );
    final candidateNames = itemNames
        .map(normalizeDocumentName)
        .where((name) => name.isNotEmpty)
        .toSet();

    for (final document in existing) {
      if (document.isDeleted || document.isLocked || document.id == excludeId) {
        continue;
      }
      final report = document.receiptData != null
          ? AiReceiptParser.parse(document.receiptData!)
          : FinancialCalculator.analyze(document.combinedText);
      if (!report.hasValues) continue;

      final smart = SmartDocumentData.from(
        smartData: document.smartData,
        receiptData: document.receiptData,
      );
      final storedTotal = report.total;
      final evidence = <DuplicateEvidence>[];

      // Falling back to document.title/createdAt here would mix a per-save
      // artifact (when this particular copy happened to be saved) into a
      // fingerprint that is supposed to represent the receipt's content. Two
      // genuinely identical receipts with no readable store/date would then
      // hash differently every time, and the fingerprint check would never
      // fire for them. Keep it symmetric with the candidate fingerprint
      // above, which has no such fallback.
      final storedFingerprint = fingerprint(
        store: smart.store,
        purchaseDate: smart.purchaseDate,
        total: storedTotal,
        currency: report.currency,
        itemNames: _readNames(document),
      );
      if (storedFingerprint == candidateFingerprint) {
        evidence.add(DuplicateEvidence.fingerprint);
      }

      final storedHash = _storedImageHash(document);
      if (imageHash != null &&
          storedHash != null &&
          imageDistance(imageHash, storedHash) <= 8) {
        evidence.add(DuplicateEvidence.image);
      }

      final sameMoney = total != null && (total - storedTotal).abs() < 0.05;
      final sameDate =
          purchaseDate != null &&
          _sameDay(purchaseDate, smart.purchaseDate ?? document.createdAt);
      final sameStore =
          store != null &&
          normalizeDocumentName(store) ==
              normalizeDocumentName(smart.store ?? document.title);
      final sharedNames = candidateNames.intersection(
        _readNames(document).map(normalizeDocumentName).toSet(),
      );
      if (sameMoney && sameDate && (sameStore || sharedNames.isNotEmpty)) {
        evidence.add(DuplicateEvidence.metadata);
      }

      if (evidence.isNotEmpty) {
        return DuplicateMatch(existing: document, evidence: evidence);
      }
    }
    return null;
  }

  static String? _storedImageHash(SavedOcrDocument document) {
    final value = document.smartData?['image_hash'];
    if (value is String && value.length == 64) return value;
    return null;
  }

  static List<String> _readNames(SavedOcrDocument document) =>
      namesFromReceiptData(document.receiptData);

  static List<String> namesFromReceiptData(Map<String, dynamic>? data) {
    final items = data?['items'];
    if (items is! List) return const <String>[];
    return items
        .whereType<Map>()
        .map((item) => (item['name'] as String?)?.trim() ?? '')
        .where((name) => name.isNotEmpty)
        .toList(growable: false);
  }

  static String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;
}
