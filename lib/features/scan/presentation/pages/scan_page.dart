import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/notifications/app_notification_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/app_logo.dart';
import '../../../../core/widgets/cycling_brand_word.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../../document_history/presentation/widgets/document_card.dart';
import '../../../document_history/services/document_export_service.dart';
import '../../../document_scan/presentation/pages/scan_result_page.dart';
import '../../../document_scan/presentation/scan_workflow.dart';
import '../../../finance/presentation/pages/document_summaries_page.dart';
import '../../../finance/presentation/pages/duplicates_page.dart';
import '../../../finance/presentation/pages/image_comparison_page.dart';
import '../../../finance/presentation/pages/price_insights_page.dart';
import '../../../finance/presentation/pages/receipt_ledger_page.dart';
import '../../../finance/presentation/pages/reminders_page.dart';
import '../../../finance/presentation/pages/smart_search_page.dart';
import '../../../finance/presentation/widgets/budget_card.dart';
import '../../../finance/presentation/widgets/financial_summary_card.dart';
import '../../../finance/presentation/widgets/smart_dashboard_card.dart';
import '../../../finance/receipt_ledger.dart';
import '../../../finance/reminder.dart';
import '../../../ocr_scanner/domain/entities/image_source_type.dart';
import '../../../ocr_scanner/presentation/viewmodels/ocr_state.dart';
import '../../../ocr_scanner/presentation/viewmodels/ocr_viewmodel.dart';
import '../../../ocr_scanner/presentation/widgets/extracted_text_card.dart';

enum _ScanSheetMode { scanner, ocrText, receipt }

class ScanPage extends StatefulWidget {
  final OcrViewModel viewModel;
  final ValueChanged<int> onNavigate;

  const ScanPage({
    super.key,
    required this.viewModel,
    required this.onNavigate,
  });

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();
  static const DocumentExportService _export = DocumentExportService();

  List<SavedOcrDocument> _recentScans = const <SavedOcrDocument>[];
  List<SavedOcrDocument> _allDocuments = const <SavedOcrDocument>[];
  int _reminderCount = 0;
  bool _loading = true;
  bool _loadError = false;
  String? _autoOpenedDocumentId;
  bool _openingResult = false;

  @override
  void initState() {
    super.initState();
    widget.viewModel.addListener(_handleOcrStateChange);
    _loadRecent();
  }

  @override
  void didUpdateWidget(covariant ScanPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.removeListener(_handleOcrStateChange);
      widget.viewModel.addListener(_handleOcrStateChange);
    }
    // MainShell rebuilds this page when the user switches back to the Scan
    // tab. Re-check the cached result's lock state so a document locked from
    // History cannot keep exposing text on this tab.
    _clearCachedResultIfUnavailable();
  }

  @override
  void dispose() {
    widget.viewModel.removeListener(_handleOcrStateChange);
    super.dispose();
  }

  void _handleOcrStateChange() {
    if (!mounted) return;
    final state = widget.viewModel.state;
    final id = state.savedDocumentId;
    final shouldOpen =
        state.status == OcrStatus.success &&
        state.canUseResult &&
        id != null &&
        id != _autoOpenedDocumentId &&
        !_openingResult;
    if (!shouldOpen) return;
    _autoOpenedDocumentId = id;
    final strings = context.strings;
    AppNotificationService.instance.show(
      id: 1001,
      title: strings.appName,
      body: strings.scanResultReadyNotification,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openCurrentResult();
    });
  }

  /// Drops the cached OCR result when its saved document was locked or removed.
  /// An unsaved result has no document to check and stays available for review.
  Future<void> _clearCachedResultIfUnavailable() async {
    final state = widget.viewModel.state;
    final documentId = state.savedDocumentId;
    if (documentId == null || !state.hasText) return;
    final document = await _history.getDocument(documentId);
    if (!mounted) return;
    if (document == null || document.isLocked) {
      widget.viewModel.clearScreen();
    }
  }

  Future<void> _loadRecent() async {
    try {
      final documents = await _history.getDocuments();
      if (!mounted) return;
      setState(() {
        _allDocuments = documents;
        _recentScans = documents.take(5).toList(growable: false);
        _loading = false;
        _loadError = false;
      });
      // Reminders are a small optional store; a failure there must not make
      // the document list look broken.
      try {
        final reminders = await ReminderStore().syncExtracted(documents);
        if (mounted) setState(() => _reminderCount = reminders.length);
      } catch (_) {
        // Keep the last known count.
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  Future<void> _runOcr(
    ImageSourceType source, {
    OcrScanMode mode = OcrScanMode.text,
  }) async {
    await widget.viewModel.pickAndScanImage(source, mode: mode);
  }

  Future<void> _openCurrentResult() async {
    if (_openingResult) return;
    final state = widget.viewModel.state;
    // A duplicate or failed write has no saved document. Opening the result
    // page would silently create one and bypass the user's duplicate choice.
    if (!state.canUseResult || state.savedDocumentId == null) return;
    _openingResult = true;
    try {
      final document = await _history.getDocument(state.savedDocumentId!);
      if (!mounted) return;
      if (document == null || document.isLocked) {
        widget.viewModel.clearScreen();
        AppSnack.show(context, context.strings.documentLocked, error: true);
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => ScanResultPage(
            imagePaths: document.imagePaths,
            documentId: document.id,
            documentTitle: document.title,
            initialExtractedTexts: document.extractedTexts.isNotEmpty
                ? document.extractedTexts
                : <String>[state.extractedText],
            initialReceiptData: document.receiptData ?? state.receiptData,
            initialSmartData: document.smartData ?? state.smartData,
            source: document.source,
          ),
        ),
      );
      if (!mounted) return;
      // The result page can lock the document while it is open. Clear the cached
      // text/image so the lock stays a real boundary on this tab too.
      await _clearCachedResultIfUnavailable();
      if (mounted) _loadRecent();
    } finally {
      _openingResult = false;
    }
  }

  Future<void> _retrySave() async {
    final saved = await widget.viewModel.retrySave();
    if (!mounted) return;
    AppSnack.show(
      context,
      saved ? context.strings.resultSaved : context.strings.saveFailed,
      error: !saved,
    );
    if (saved) {
      await _loadRecent();
      final id = widget.viewModel.state.savedDocumentId;
      if (id != null) {
        _autoOpenedDocumentId = id;
        await _openCurrentResult();
      }
    }
  }

  Future<void> _pushSmartPage(Widget page) async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _loadRecent();
  }

  void _openLedger() => _pushSmartPage(const ReceiptLedgerPage());

  void _openSmartSearch() => _pushSmartPage(const SmartSearchPage());

  void _openPriceInsights() => _pushSmartPage(const PriceInsightsPage());

  void _openReminders() => _pushSmartPage(const RemindersPage());

  void _openSummaries() => _pushSmartPage(const DocumentSummariesPage());

  void _openDuplicates() => _pushSmartPage(const DuplicatesPage());

  void _openComparison() => _pushSmartPage(const ImageComparisonPage());

  Future<void> _openDuplicate(String documentId) async {
    final document = await const DocumentHistoryService().getDocument(
      documentId,
    );
    if (!mounted) return;
    if (document == null) {
      AppSnack.show(context, context.strings.loadFailed, error: true);
      return;
    }
    await DocumentActions.open(context, document, onChanged: _loadRecent);
    if (mounted) widget.viewModel.clearScreen();
  }

  Future<void> _saveDuplicateAnyway() async {
    final saved = await widget.viewModel.saveDuplicateAnyway();
    if (!mounted) return;
    AppSnack.show(
      context,
      saved ? context.strings.duplicateSaveAnyway : context.strings.saveFailed,
      error: !saved,
    );
    if (saved) {
      await _loadRecent();
      // After the user confirms saving a duplicate, open the saved result.
      final id = widget.viewModel.state.savedDocumentId;
      if (id != null) {
        _autoOpenedDocumentId = id;
        await _openCurrentResult();
      }
    }
  }

  Future<void> _exportCurrent(DocumentTextFormat format) async {
    final state = widget.viewModel.state;
    final strings = context.strings;
    if (!state.hasText) {
      AppSnack.show(context, strings.exportEmptyText, error: true);
      return;
    }
    try {
      final saved = await _export.exportTextDocument(
        text: state.extractedText,
        fileName: sanitizeFileName(
          state.savedDocumentTitle ?? 'OCR ${formatDateTime(DateTime.now())}',
        ),
        format: format,
        dialogTitle: strings.exportMenu,
      );
      if (mounted) {
        AppSnack.show(
          context,
          saved ? strings.exportSuccess : strings.exportFailed,
          error: !saved,
        );
      }
    } catch (_) {
      if (mounted) AppSnack.show(context, strings.exportFailed, error: true);
    }
  }

  Future<void> _scanAndReload(Future<void> Function() action) async {
    await action();
    if (mounted) _loadRecent();
  }

  void _showWebNotice() {
    AppSnack.show(context, context.strings.scanWebUnavailable);
  }

  void _showScannerSheet() => _showSourceSheet(mode: _ScanSheetMode.scanner);

  void _showOcrSheet() => _showSourceSheet(mode: _ScanSheetMode.ocrText);

  void _showReceiptSheet() => _showSourceSheet(mode: _ScanSheetMode.receipt);

  Future<void> _showSourceSheet({required _ScanSheetMode mode}) async {
    final ocrOnly = mode != _ScanSheetMode.scanner;
    // Document scanning (ML Kit/crop workflow) is app-only. OCR image picking
    // works on web, so only the scanner sheet is blocked there.
    if (kIsWeb && !ocrOnly) {
      _showWebNotice();
      return;
    }
    final strings = context.strings;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: context.colors.surfaceElevated,
      builder: (sheetContext) {
        final sheetColors = sheetContext.colors;
        Widget item(String value, IconData icon, String label) => Material(
          // Keep the card background visible while restoring ListTile ink.
          color: Colors.transparent,
          child: ListTile(
            minLeadingWidth: 36,
            leading: Icon(icon, color: sheetColors.primary),
            title: Text(label),
            onTap: () => Navigator.pop(sheetContext, value),
          ),
        );

        Widget group({
          required IconData icon,
          required String label,
          required List<Widget> options,
        }) {
          return SurfaceCard(
            radius: 18,
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 2),
                  child: Row(
                    children: [
                      Icon(icon, size: 17, color: sheetColors.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            color: sheetColors.primary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ...options,
              ],
            ),
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 0, 2, 10),
                    child: Text(
                      strings.chooseScanSource,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (mode == _ScanSheetMode.ocrText)
                    group(
                      icon: Icons.text_snippet_rounded,
                      label: strings.ocrSectionTitle,
                      options: [
                        item(
                          'ocr_camera',
                          Icons.camera_alt_outlined,
                          strings.sourceOcrCamera,
                        ),
                        item(
                          'ocr_gallery',
                          Icons.photo_library_outlined,
                          strings.sourceOcrGallery,
                        ),
                      ],
                    )
                  else if (mode == _ScanSheetMode.receipt)
                    group(
                      icon: Icons.receipt_long_rounded,
                      label: strings.receiptScannerSectionTitle,
                      options: [
                        item(
                          'receipt_camera',
                          Icons.camera_alt_outlined,
                          strings.sourceReceiptCamera,
                        ),
                        item(
                          'receipt_gallery',
                          Icons.photo_library_outlined,
                          strings.sourceReceiptGallery,
                        ),
                      ],
                    )
                  else
                    group(
                      icon: Icons.document_scanner_rounded,
                      label: strings.scanSectionTitle,
                      options: [
                        item(
                          'scanner_camera',
                          Icons.document_scanner_outlined,
                          strings.sourceScannerCamera,
                        ),
                        item(
                          'scanner_gallery',
                          Icons.image_search_outlined,
                          strings.sourceScannerGallery,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'scanner_camera':
        await _scanAndReload(() => ScanWorkflow.scanWithCamera(context));
      case 'scanner_gallery':
        await _scanAndReload(() => ScanWorkflow.scanFromGallery(context));
      case 'ocr_camera':
        await _runOcr(ImageSourceType.camera, mode: OcrScanMode.text);
      case 'ocr_gallery':
        await _runOcr(ImageSourceType.gallery, mode: OcrScanMode.text);
      case 'receipt_camera':
        await _runOcr(ImageSourceType.camera, mode: OcrScanMode.receipt);
      case 'receipt_gallery':
        await _runOcr(ImageSourceType.gallery, mode: OcrScanMode.receipt);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final ledger = ReceiptLedger.fromDocuments(_allDocuments);

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final isOcrLoading = widget.viewModel.state.isLoading;
            return Stack(
              children: [
                RefreshIndicator(
                  color: colors.primary,
                  onRefresh: _loadRecent,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 120),
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const AppLogo(size: 46),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CyclingBrandWord(
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    height: 1.25,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  strings.tagline,
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 12.5,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HeaderSettingsButton(
                            onTap: () => widget.onNavigate(3),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      InfoBanner(
                        icon: AppConfig.isOcrConfigured
                            ? Icons.auto_awesome_rounded
                            : Icons.key_off_rounded,
                        text: AppConfig.isOcrConfigured
                            ? strings.ocrReady
                            : strings.ocrNotConfigured,
                        color: AppConfig.isOcrConfigured
                            ? colors.primary
                            : colors.warning,
                      ),
                      const SizedBox(height: 20),
                      // Hero: large circular scan button like the reference design.
                      Center(
                        child: FilledButton(
                          onPressed: isOcrLoading
                              ? null
                              : (kIsWeb
                                    ? _showReceiptSheet
                                    : _showScannerSheet),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            elevation: 0,
                            shadowColor: Colors.transparent,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 148,
                                height: 148,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const SweepGradient(
                                    startAngle: -math.pi / 2,
                                    colors: [
                                      Color(0xFFFF8A3D),
                                      Color(0xFFEC4899),
                                      Color(0xFF8B5CF6),
                                      Color(0xFFEC4899),
                                      Color(0xFFFF8A3D),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: colors.primary.withValues(
                                        alpha: 0.40,
                                      ),
                                      blurRadius: 36,
                                      spreadRadius: 4,
                                    ),
                                  ],
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.document_scanner_rounded,
                                    size: 58,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    strings.scanAction,
                                    style: TextStyle(
                                      color: colors.textPrimary,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 24,
                                    color: colors.textPrimary,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Quick actions: import an image or open the library.
                      Row(
                        children: [
                          Expanded(
                            child: _QuickActionCard(
                              icon: Icons.image_rounded,
                              label: strings.importImage,
                              onTap: isOcrLoading
                                  ? null
                                  : () => _runOcr(ImageSourceType.gallery),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _QuickActionCard(
                              icon: Icons.folder_rounded,
                              label: strings.myDocuments,
                              gradient: const LinearGradient(
                                begin: Alignment.topRight,
                                end: Alignment.bottomLeft,
                                colors: [Color(0xFFF97316), Color(0xFFEF4444)],
                              ),
                              onTap: () => widget.onNavigate(1),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      SurfaceCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (kIsWeb) ...[
                              InfoBanner(
                                icon: Icons.info_outline_rounded,
                                text: strings.scanWebUnavailable,
                                color: colors.warning,
                              ),
                              const SizedBox(height: 12),
                            ],
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonalIcon(
                                    onPressed: widget.viewModel.state.isLoading
                                        ? null
                                        : _showReceiptSheet,
                                    icon: const Icon(
                                      Icons.receipt_long_rounded,
                                      size: 19,
                                    ),
                                    label: Text(strings.receiptScannerAction),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 50),
                                      textStyle: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: widget.viewModel.state.isLoading
                                        ? null
                                        : _showOcrSheet,
                                    icon: const Icon(
                                      Icons.text_snippet_rounded,
                                      size: 19,
                                    ),
                                    label: Text(strings.ocrSectionTitle),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: colors.secondary,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 50),
                                      textStyle: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 18),
                      SmartDashboardCard(
                        ledger: ledger,
                        reminderCount: _reminderCount,
                        // Scanner is app-only; receipt/OCR are available on web.
                        onScan: kIsWeb ? _showReceiptSheet : _showScannerSheet,
                        showScanAction: true,
                        onLedger: _openLedger,
                        onSearch: _openSmartSearch,
                        onAnalytics: _openPriceInsights,
                        onReminders: _openReminders,
                        onSummaries: _openSummaries,
                        onDuplicates: _openDuplicates,
                        onCompare: _openComparison,
                      ),
                      const SizedBox(height: 18),
                      BudgetCard(ledger: ledger),
                      const SizedBox(height: 18),
                      Builder(
                        builder: (context) {
                          final state = widget.viewModel.state;
                          if (state.status == OcrStatus.initial ||
                              state.isLoading) {
                            return const SizedBox.shrink();
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SectionHeader(title: strings.resultTitle),
                              const SizedBox(height: 10),
                              _resultCard(context, state),
                              const SizedBox(height: 18),
                            ],
                          );
                        },
                      ),
                      SectionHeader(
                        title: strings.recentDocuments,
                        icon: Icons.history_rounded,
                        actionLabel: strings.viewAll,
                        onAction: () => widget.onNavigate(2),
                      ),
                      const SizedBox(height: 10),
                      if (_loading)
                        const AppSkeletonList(count: 3)
                      else if (_loadError)
                        SurfaceCard(
                          child: AppErrorState(
                            message: strings.loadFailed,
                            onRetry: _loadRecent,
                          ),
                        )
                      else if (_recentScans.isEmpty)
                        SurfaceCard(
                          child: AppEmptyState(
                            icon: Icons.document_scanner_outlined,
                            title: strings.noRecentScans,
                            message: kIsWeb
                                ? strings.scanWebUnavailable
                                : strings.noDocumentsHint,
                            actionLabel: kIsWeb
                                ? strings.receiptScannerAction
                                : strings.scanAction,
                            onAction: kIsWeb
                                ? _showReceiptSheet
                                : _showScannerSheet,
                            compact: true,
                          ),
                        )
                      else
                        for (final document in _recentScans)
                          DocumentCard(
                            document: document,
                            onTap: () => DocumentActions.open(
                              context,
                              document,
                              onChanged: _loadRecent,
                            ),
                            onMenu: () => DocumentActions.showMenu(
                              context,
                              document,
                              onChanged: _loadRecent,
                            ),
                          ),
                    ],
                  ),
                ),
                if (isOcrLoading)
                  Positioned.fill(
                    child: AbsorbPointer(
                      absorbing: true,
                      child: _OcrLoadingOverlay(message: strings.ocrRunning),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _resultCard(BuildContext context, OcrState state) {
    final colors = context.colors;
    final strings = context.strings;
    final financial = state.financialReport;
    final statusSubtitle = switch (state.saveStatus) {
      OcrSaveStatus.saved => state.savedDocumentTitle ?? strings.resultSaved,
      OcrSaveStatus.duplicate => strings.duplicateTitle,
      OcrSaveStatus.failed => strings.resultNotSaved,
      OcrSaveStatus.unsaved => strings.resultNotSaved,
    };

    if (state.isLoading) {
      return const SizedBox.shrink();
    }

    if (state.hasError) {
      final message = switch (state.errorKind) {
        OcrErrorKind.offline => strings.offlineMessage,
        OcrErrorKind.rateLimit => strings.ocrRateLimit,
        OcrErrorKind.configuration => strings.ocrConfigFailed,
        OcrErrorKind.generic => state.errorMessage ?? strings.error,
        OcrErrorKind.none => strings.error,
      };
      final canRetrySameImage =
          state.selectedImage != null &&
          state.errorKind == OcrErrorKind.offline;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExtractedTextCard(text: message, isError: true),
          const SizedBox(height: 8),
          if (canRetrySameImage)
            FilledButton.icon(
              onPressed: widget.viewModel.retrySelectedImage,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(strings.retrySameImage),
            )
          else
            OutlinedButton.icon(
              onPressed: _showScannerSheet,
              icon: const Icon(Icons.document_scanner_outlined),
              label: Text(strings.retry),
            ),
        ],
      );
    }

    return SurfaceCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GradientIcon(
                icon: Icons.auto_awesome_rounded,
                size: 38,
                iconSize: 19,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.resultTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      statusSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: strings.clearResult,
                onPressed: widget.viewModel.clearScreen,
                icon: Icon(Icons.close_rounded, color: colors.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (state.selectedImage != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: AppImage(
                path: state.selectedImage!.path,
                height: 150,
                width: double.infinity,
                cacheWidth:
                    (MediaQuery.sizeOf(context).width *
                            MediaQuery.devicePixelRatioOf(context))
                        .round()
                        .clamp(1, 1440),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          const SizedBox(height: 10),
          ExtractedTextCard(text: state.extractedText, dense: true),
          if (financial.hasValues) ...[
            const SizedBox(height: 10),
            FinancialSummaryCard(report: financial, compact: true),
          ],
          if (state.duplicateDocumentId != null) ...[
            const SizedBox(height: 10),
            SurfaceCard(
              color: colors.warning.withValues(alpha: 0.09),
              border: Border.all(color: colors.warning.withValues(alpha: 0.28)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.content_copy_rounded,
                        size: 18,
                        color: colors.warning,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.duplicateTitle,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.duplicateMessage(
                      state.duplicateDocumentTitle ?? strings.documentTitle,
                    ),
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () =>
                            _openDuplicate(state.duplicateDocumentId!),
                        child: Text(strings.duplicateOpen),
                      ),
                      OutlinedButton(
                        onPressed: _saveDuplicateAnyway,
                        child: Text(strings.duplicateSaveAnyway),
                      ),
                      TextButton(
                        onPressed: widget.viewModel.clearScreen,
                        child: Text(strings.duplicateDiscard),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          if (state.saveStatus == OcrSaveStatus.failed) ...[
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _retrySave,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(strings.retrySave),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.canUseResult
                      ? () => _openCurrentResult()
                      : null,
                  icon: const Icon(Icons.open_in_new_rounded, size: 18),
                  label: Text(strings.openResult),
                ),
              ),
              const SizedBox(width: 8),
              _ExportIcon(
                icon: Icons.text_snippet_outlined,
                tooltip: strings.exportTxt,
                onTap: state.canUseResult
                    ? () => _exportCurrent(DocumentTextFormat.txt)
                    : null,
              ),
              _ExportIcon(
                icon: Icons.description_outlined,
                tooltip: strings.exportDoc,
                onTap: state.canUseResult
                    ? () => _exportCurrent(DocumentTextFormat.doc)
                    : null,
              ),
              _ExportIcon(
                icon: Icons.picture_as_pdf_outlined,
                tooltip: strings.exportTextPdf,
                onTap: state.canUseResult
                    ? () => _exportCurrent(DocumentTextFormat.pdf)
                    : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ExportIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _ExportIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      icon: Icon(icon, size: 21),
      color: context.colors.primary,
    );
  }
}

class _OcrLoadingOverlay extends StatefulWidget {
  final String message;
  const _OcrLoadingOverlay({required this.message});

  @override
  State<_OcrLoadingOverlay> createState() => _OcrLoadingOverlayState();
}

class _OcrLoadingOverlayState extends State<_OcrLoadingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ColoredBox(
      color: colors.background.withValues(alpha: 0.72),
      child: Center(
        child: SurfaceCard(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 210,
                height: 210,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) {
                    final t = _controller.value;
                    final angle = t * 2 * math.pi;
                    // A gentle orbit keeps the scan indicator active without
                    // an expensive blur or heavy visual effect.
                    final dx = 62 * math.sin(angle) + 8 * math.sin(angle * 2.4);
                    final dy = 48 * math.cos(angle * 0.95) - 8;
                    final tilt = -0.22 + 0.10 * math.sin(angle * 1.7);
                    final bob = 2.0 * math.sin(angle * 2.0);
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: 126,
                          height: 164,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: colors.border, width: 2),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.20),
                                blurRadius: 0,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              color: colors.surfaceElevated,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.description_rounded,
                                  size: 58,
                                  color: colors.primary,
                                ),
                                const SizedBox(height: 8),
                                for (final width in <double>[54, 42, 48])
                                  Container(
                                    width: width,
                                    height: 4,
                                    margin: const EdgeInsets.only(bottom: 5),
                                    decoration: BoxDecoration(
                                      color: colors.textSecondary.withValues(
                                        alpha: 0.55,
                                      ),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: Offset(dx, dy + bob),
                          child: Transform.rotate(
                            angle: tilt,
                            child: const _DocumentMagnifier(size: 86),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DocumentMagnifier extends StatelessWidget {
  final double size;

  const _DocumentMagnifier({required this.size});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final lensSize = size * 0.76;

    return SizedBox(
      width: size * 1.12,
      height: size * 1.18,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: lensSize * 0.64,
            top: lensSize * 0.62,
            child: Transform.rotate(
              angle: math.pi / 4,
              child: Container(
                width: size * 0.18,
                height: size * 0.43,
                decoration: BoxDecoration(
                  color: colors.secondary,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: colors.surface, width: 2),
                ),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              width: lensSize,
              height: lensSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colors.primary.withValues(alpha: 0.14),
                border: Border.all(color: colors.primary, width: 5),
              ),
              child: Icon(
                Icons.search_rounded,
                size: lensSize * 0.58,
                color: colors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A compact shortcut card used on the scan home (import image / library).
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Gradient? gradient;

  const _QuickActionCard({
    required this.icon,
    required this.label,
    this.onTap,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final onColor = gradient != null ? Colors.white : colors.textPrimary;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            gradient: gradient,
            color: gradient != null
                ? null
                : (isDark ? colors.surfaceElevated : colors.surface),
            borderRadius: BorderRadius.circular(20),
            border: gradient != null ? null : Border.all(color: colors.border),
            boxShadow: [
              BoxShadow(
                color: gradient != null
                    ? gradient!.colors.last.withValues(alpha: 0.35)
                    : Colors.black.withValues(alpha: isDark ? 0.18 : 0.05),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              gradient != null
                  ? Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(13),
                      ),
                      child: Icon(icon, size: 20, color: Colors.white),
                    )
                  : GradientIcon(icon: icon, size: 40, iconSize: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: onColor,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: gradient != null
                    ? Colors.white.withValues(alpha: 0.9)
                    : colors.textSecondary,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round settings shortcut in the scan header (opens the Account tab).
class _HeaderSettingsButton extends StatelessWidget {
  final VoidCallback? onTap;

  const _HeaderSettingsButton({this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: isDark ? colors.surfaceElevated : colors.surface,
      shape: CircleBorder(side: BorderSide(color: colors.border)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(
            Icons.settings_rounded,
            size: 22,
            color: colors.textSecondary,
          ),
        ),
      ),
    );
  }
}
