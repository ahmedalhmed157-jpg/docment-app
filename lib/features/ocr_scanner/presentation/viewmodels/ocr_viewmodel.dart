import 'package:flutter/foundation.dart';

import '../../../../core/error/failures.dart';
import '../../../../core/platform/app_file.dart';
import '../../../../core/utils/formatters.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../finance/ai_receipt_parser.dart';
import '../../../finance/financial_calculator.dart';
import '../../../finance/receipt_duplicate_detector.dart';
import '../../domain/entities/ocr_result.dart';
import '../../domain/entities/image_source_type.dart';
import '../../domain/usecases/scan_image_usecase.dart';
import 'ocr_state.dart';

class OcrViewModel extends ChangeNotifier {
  final PickImageUseCase pickImageUseCase;
  final ExtractTextUseCase extractTextUseCase;

  OcrState _state = OcrState.initial();
  OcrState get state => _state;

  OcrViewModel({
    required this.pickImageUseCase,
    required this.extractTextUseCase,
  });

  OcrResult? _lastResult;
  AppFile? _lastImage;
  Map<String, dynamic>? _lastSmartData;

  void _emit(OcrState newState) {
    _state = newState;
    notifyListeners();
  }

  /// Adds a local average hash so a re-photographed receipt is still recognised
  /// as the same document. Hashing never blocks or fails the OCR result.
  Future<Map<String, dynamic>?> _withImageHash(
    Map<String, dynamic>? data,
    String path,
  ) async {
    try {
      final bytes = await readAppFileBytes(path);
      final hash = await ReceiptDuplicateDetector.imageHash(bytes);
      if (hash == null) return data;
      return <String, dynamic>{...?data, 'image_hash': hash};
    } catch (_) {
      return data;
    }
  }

  Future<(String?, String?)> _persistLast() async {
    final result = _lastResult;
    final image = _lastImage;
    if (result == null || image == null) return (null, null);
    try {
      final title = 'OCR ${formatDateTime(DateTime.now())}';
      final saved = await const DocumentHistoryService().saveDocument(
        title: title,
        source: 'ocr',
        imagePaths: <String>[image.path],
        extractedTexts: <String>[result.text],
        receiptData: result.receipt,
        smartData: _lastSmartData,
      );
      return (saved.id, saved.title);
    } catch (_) {
      return (null, null);
    }
  }

  /// Called when the user confirms that a flagged duplicate is a genuine new
  /// purchase. The original OCR result is reused; no second network call.
  Future<bool> saveDuplicateAnyway() async {
    if (_state.duplicateDocumentId == null || _lastResult == null) return false;
    final saved = await _persistLast();
    _emit(
      _state.copyWith(
        savedDocumentId: saved.$1,
        savedDocumentTitle: saved.$2,
        saveStatus: saved.$1 != null
            ? OcrSaveStatus.saved
            : OcrSaveStatus.failed,
        clearDuplicate: true,
      ),
    );
    return saved.$1 != null;
  }

  /// Retries only a failed local write. A flagged duplicate must first be
  /// confirmed through [saveDuplicateAnyway] so this cannot silently create a
  /// second copy.
  Future<bool> retrySave() async {
    if (_state.duplicateDocumentId != null ||
        _lastResult == null ||
        _lastImage == null) {
      return false;
    }
    final saved = await _persistLast();
    _emit(
      _state.copyWith(
        savedDocumentId: saved.$1,
        savedDocumentTitle: saved.$2,
        saveStatus: saved.$1 != null
            ? OcrSaveStatus.saved
            : OcrSaveStatus.failed,
      ),
    );
    return saved.$1 != null;
  }

  Future<void> pickAndScanImage(
    ImageSourceType source, {
    OcrScanMode mode = OcrScanMode.text,
  }) async {
    if (_state.isLoading) return;
    final imageFile = await pickImageUseCase(source);
    if (imageFile == null) return;
    await _process(imageFile, mode: mode);
  }

  /// Retries OCR on the image that produced the last error. No picker is shown,
  /// which makes the offline/temporary-failure recovery path immediate.
  Future<void> retrySelectedImage() async {
    if (_state.isLoading) return;
    final imageFile = _state.selectedImage;
    if (imageFile == null) return;
    await _process(imageFile, mode: _state.scanMode);
  }

  Future<void> _process(AppFile imageFile, {required OcrScanMode mode}) async {
    _emit(
      OcrState(
        status: OcrStatus.loading,
        selectedImage: imageFile,
        scanMode: mode,
      ),
    );

    try {
      final result = await extractTextUseCase(imageFile);
      // Receipt mode parses totals/items. Text mode keeps the same OCR output
      // but skips the receipt/totals UI so it behaves as plain text extraction.
      final receiptData = mode == OcrScanMode.receipt ? result.receipt : null;
      final report = receiptData != null
          ? AiReceiptParser.parse(receiptData)
          : (mode == OcrScanMode.receipt
                ? FinancialCalculator.analyze(result.text)
                : FinancialReport.empty);
      final smartData = await _withImageHash(result.smartData, imageFile.path);
      _lastResult = OcrResult(
        text: result.text,
        receipt: receiptData,
        smartData: result.smartData,
      );
      _lastImage = imageFile;
      _lastSmartData = smartData;

      DuplicateMatch? duplicate;
      try {
        duplicate = ReceiptDuplicateDetector.findForData(
          smartData: smartData,
          receiptData: result.receipt,
          report: report,
          existing: await const DocumentHistoryService().getDocuments(),
        );
      } catch (_) {
        // A failed duplicate check must not block scanning; the document is
        // saved normally and the user can still review it later.
      }

      // A history entry is useful even when persistence is unavailable, so a
      // storage failure must not turn a successful OCR request into an error.
      String? savedId;
      String? savedTitle;
      if (duplicate == null) {
        final saved = await _persistLast();
        savedId = saved.$1;
        savedTitle = saved.$2;
      }
      final saveStatus = duplicate != null
          ? OcrSaveStatus.duplicate
          : savedId != null
          ? OcrSaveStatus.saved
          : OcrSaveStatus.failed;

      _emit(
        OcrState(
          status: OcrStatus.success,
          selectedImage: imageFile,
          extractedText: result.text,
          scanMode: mode,
          receiptData: receiptData,
          smartData: smartData,
          financialReport: report,
          savedDocumentId: savedId,
          savedDocumentTitle: savedTitle,
          saveStatus: saveStatus,
          duplicateDocumentId: duplicate?.existing.id,
          duplicateDocumentTitle: duplicate?.existing.title,
        ),
      );
    } on NetworkFailure {
      _emit(
        OcrState(
          status: OcrStatus.error,
          selectedImage: imageFile,
          scanMode: mode,
          errorKind: OcrErrorKind.offline,
        ),
      );
    } on OcrConfigurationFailure catch (failure) {
      _emit(
        OcrState(
          status: OcrStatus.error,
          selectedImage: imageFile,
          scanMode: mode,
          errorMessage: failure.message,
          errorKind: OcrErrorKind.configuration,
        ),
      );
    } on OcrRateLimitFailure {
      _emit(
        OcrState(
          status: OcrStatus.error,
          selectedImage: imageFile,
          scanMode: mode,
          errorKind: OcrErrorKind.rateLimit,
        ),
      );
    } on Failure catch (failure) {
      _emit(
        OcrState(
          status: OcrStatus.error,
          selectedImage: imageFile,
          scanMode: mode,
          errorMessage: failure.message,
          errorKind: OcrErrorKind.generic,
        ),
      );
    } catch (_) {
      _emit(
        OcrState(
          status: OcrStatus.error,
          selectedImage: imageFile,
          scanMode: mode,
          errorKind: OcrErrorKind.generic,
        ),
      );
    }
  }

  void clearScreen() {
    _emit(OcrState.initial());
  }
}
