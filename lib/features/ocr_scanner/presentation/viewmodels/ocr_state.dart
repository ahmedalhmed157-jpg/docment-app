import '../../../../core/platform/app_file.dart';
import '../../../finance/financial_calculator.dart';

enum OcrStatus { initial, loading, success, error }

/// Distinguishes a usable result from a duplicate or a failed write. The UI
/// must not offer to open/export a result that was never persisted.
enum OcrSaveStatus { unsaved, saved, duplicate, failed }

/// Lets the UI choose a localized message without parsing service error text.
enum OcrErrorKind { none, offline, configuration, rateLimit, generic }

/// Text-only OCR extracts readable text. Receipt mode also parses totals/items.
enum OcrScanMode { text, receipt }

class OcrState {
  final OcrStatus status;
  final AppFile? selectedImage;
  final String extractedText;
  final OcrScanMode scanMode;

  /// Structured receipt from the same Gemini request, when the image was a
  /// purchase receipt. Null for ordinary documents.
  final Map<String, dynamic>? receiptData;

  /// Seller, dates, summary and fields the model could not read confidently.
  /// Stored separately so non-receipt documents keep their intelligence too.
  final Map<String, dynamic>? smartData;
  final FinancialReport financialReport;
  final String? errorMessage;
  final OcrErrorKind errorKind;
  final String? savedDocumentId;
  final String? savedDocumentTitle;
  final OcrSaveStatus saveStatus;

  /// Set when the scan matches a document that is already saved. The UI asks
  /// the user before creating a second copy.
  final String? duplicateDocumentId;
  final String? duplicateDocumentTitle;

  const OcrState({
    this.status = OcrStatus.initial,
    this.selectedImage,
    this.extractedText = '',
    this.scanMode = OcrScanMode.text,
    this.receiptData,
    this.smartData,
    this.financialReport = FinancialReport.empty,
    this.errorMessage,
    this.errorKind = OcrErrorKind.none,
    this.savedDocumentId,
    this.savedDocumentTitle,
    this.saveStatus = OcrSaveStatus.unsaved,
    this.duplicateDocumentId,
    this.duplicateDocumentTitle,
  });

  factory OcrState.initial() => const OcrState();

  bool get isLoading => status == OcrStatus.loading;
  bool get hasImage => selectedImage != null;
  bool get hasText => extractedText.isNotEmpty;
  // Offline and rate-limit failures intentionally have no raw service message;
  // the UI supplies a localized one from errorKind, so the status alone decides.
  bool get hasError => status == OcrStatus.error;

  /// Opening the result page would create a new document, so only a result
  /// that is already saved may be opened or exported from this screen.
  bool get canUseResult =>
      status == OcrStatus.success && saveStatus == OcrSaveStatus.saved;

  OcrState copyWith({
    OcrStatus? status,
    AppFile? selectedImage,
    String? extractedText,
    OcrScanMode? scanMode,
    Map<String, dynamic>? receiptData,
    bool clearReceiptData = false,
    Map<String, dynamic>? smartData,
    bool clearSmartData = false,
    FinancialReport? financialReport,
    String? errorMessage,
    OcrErrorKind? errorKind,
    bool clearError = false,
    String? savedDocumentId,
    String? savedDocumentTitle,
    bool clearSavedDocument = false,
    OcrSaveStatus? saveStatus,
    String? duplicateDocumentId,
    String? duplicateDocumentTitle,
    bool clearDuplicate = false,
  }) {
    return OcrState(
      status: status ?? this.status,
      selectedImage: selectedImage ?? this.selectedImage,
      extractedText: extractedText ?? this.extractedText,
      scanMode: scanMode ?? this.scanMode,
      receiptData: clearReceiptData ? null : (receiptData ?? this.receiptData),
      smartData: clearSmartData ? null : (smartData ?? this.smartData),
      financialReport: financialReport ?? this.financialReport,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      errorKind: clearError ? OcrErrorKind.none : (errorKind ?? this.errorKind),
      savedDocumentId: clearSavedDocument
          ? null
          : (savedDocumentId ?? this.savedDocumentId),
      savedDocumentTitle: clearSavedDocument
          ? null
          : (savedDocumentTitle ?? this.savedDocumentTitle),
      saveStatus: saveStatus ?? this.saveStatus,
      duplicateDocumentId: clearDuplicate
          ? null
          : (duplicateDocumentId ?? this.duplicateDocumentId),
      duplicateDocumentTitle: clearDuplicate
          ? null
          : (duplicateDocumentTitle ?? this.duplicateDocumentTitle),
    );
  }
}
