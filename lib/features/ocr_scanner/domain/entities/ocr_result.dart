/// Text read from an image plus the optional structured receipt data returned
/// by the model in the same request.
class OcrResult {
  final String text;

  /// Validated only as a JSON object at the datasource boundary. Domain-level
  /// validation happens in the finance parser before any value is trusted.
  final Map<String, dynamic>? receipt;

  /// Document-level intelligence (seller, dates, summary, fields the model
  /// was unsure about). Kept separate from [receipt] so non-receipt documents
  /// can still carry a summary and important dates.
  final Map<String, dynamic>? smartData;

  const OcrResult({required this.text, this.receipt, this.smartData});

  bool get hasReceipt => receipt != null;
}
