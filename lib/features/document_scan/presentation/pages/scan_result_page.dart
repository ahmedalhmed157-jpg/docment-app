import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/platform/app_file.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/app_image.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/widgets/lock_dialogs.dart';
import '../../../document_history/services/document_export_service.dart';
import '../../../document_history/services/document_lock_service.dart';
import '../../document_scan_image_processor.dart';
import '../document_filter_labels.dart';
import '../../../finance/ai_receipt_parser.dart';
import '../../../finance/financial_calculator.dart';
import '../../../finance/presentation/widgets/smart_review_card.dart';
import '../../../finance/smart_document_data.dart';
import '../../../finance/presentation/widgets/financial_summary_card.dart';
import '../../../ocr_scanner/data/datasources/gemini_ocr_datasource.dart';
import '../../../ocr_scanner/presentation/widgets/extracted_text_card.dart';

/// Universal document detail screen. It shows the scanned pages, the extracted
/// OCR text (editable after unlocking), and all export options.
class ScanResultPage extends StatefulWidget {
  final List<String> imagePaths;
  final String? documentId;
  final String? documentTitle;
  final List<String> initialExtractedTexts;
  final Map<String, dynamic>? initialReceiptData;
  final Map<String, dynamic>? initialSmartData;
  final String? source;

  const ScanResultPage({
    super.key,
    required this.imagePaths,
    this.documentId,
    this.documentTitle,
    this.initialExtractedTexts = const <String>[],
    this.initialReceiptData,
    this.initialSmartData,
    this.source,
  });

  @override
  State<ScanResultPage> createState() => _ScanResultPageState();
}

class _ScanResultPageState extends State<ScanResultPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();
  static const DocumentExportService _export = DocumentExportService();
  static const GeminiOcrDataSource _ocr = GeminiOcrDataSource();

  late List<String> _imagePaths;

  /// Original saved paths, kept so filters can always start from the unfiltered
  /// page instead of stacking on top of the previous result.
  late List<String> _sourceImagePaths;
  final Map<int, DocumentImageFilter> _filters = <int, DocumentImageFilter>{};
  bool _isFiltering = false;
  late List<String> _texts;
  Map<String, dynamic>? _receiptData;
  Map<String, dynamic>? _smartData;
  late String _documentId;
  late String _documentTitle;
  late String _source;

  SavedOcrDocument? _document;
  String? _lockHash;
  bool _unlockedForSession = false;
  bool _isBusy = false;
  bool _isUnlocking = false;
  bool _isExporting = false;
  bool _isLoading = true;

  bool get _isLocked => _lockHash != null && _lockHash!.isNotEmpty;
  bool get _textHidden => _isLocked && !_unlockedForSession;
  bool get _isSaved => _document?.isSaved ?? false;
  bool get _hasText => _texts.any((text) => text.trim().isNotEmpty);
  bool get _hasImages => _imagePaths.isNotEmpty;
  int get _pageCount =>
      _texts.length > _imagePaths.length ? _texts.length : _imagePaths.length;

  String get _combinedText => _texts
      .asMap()
      .entries
      .where((entry) => entry.value.trim().isNotEmpty)
      .map((entry) {
        if (_texts.where((text) => text.trim().isNotEmpty).length == 1) {
          return entry.value.trim();
        }
        return '--- ${entry.key + 1} ---\n${entry.value.trim()}';
      })
      .join('\n\n');

  /// Filter name per page, persisted with the document so a saved filtered
  /// page can still be compared with its original after reopening.
  List<String> _pageFilterNames() => List<String>.generate(
    _pageCount,
    (index) => (_filters[index] ?? DocumentImageFilter.original).name,
  );

  bool _canCompare(int index) =>
      index < _sourceImagePaths.length &&
      index < _imagePaths.length &&
      (_sourceImagePaths[index] != _imagePaths[index] ||
          (_filters[index] ?? DocumentImageFilter.original) !=
              DocumentImageFilter.original);

  void _restoreFilters(Iterable<String>? names) {
    _filters.clear();
    if (names == null) return;
    var index = 0;
    for (final name in names) {
      if (index >= _sourceImagePaths.length) break;
      for (final filter in DocumentImageFilter.values) {
        if (filter.name == name && filter != DocumentImageFilter.original) {
          _filters[index] = filter;
          break;
        }
      }
      index++;
    }
  }

  @override
  void initState() {
    super.initState();
    _imagePaths = List<String>.of(widget.imagePaths);
    _sourceImagePaths = List<String>.of(widget.imagePaths);
    _receiptData = widget.initialReceiptData == null
        ? null
        : Map<String, dynamic>.from(widget.initialReceiptData!);
    _smartData = widget.initialSmartData == null
        ? null
        : Map<String, dynamic>.from(widget.initialSmartData!);
    _texts = List<String>.generate(
      _imagePaths.length > widget.initialExtractedTexts.length
          ? _imagePaths.length
          : widget.initialExtractedTexts.length,
      (index) => index < widget.initialExtractedTexts.length
          ? widget.initialExtractedTexts[index]
          : '',
      growable: true,
    );
    _source =
        widget.source ??
        (_texts.any((text) => text.trim().isNotEmpty) ? 'ocr' : 'scan');
    _documentId =
        widget.documentId ?? DateTime.now().microsecondsSinceEpoch.toString();
    _documentTitle = widget.documentTitle ?? _newDocumentTitle();

    if (widget.documentId != null) {
      _loadDocument();
    } else {
      _persistNewDocument().whenComplete(() {
        if (mounted) setState(() => _isLoading = false);
      });
    }
  }

  String _newDocumentTitle() {
    final stamp = formatDateTime(DateTime.now());
    return _source == 'ocr'
        ? 'OCR $stamp'
        : context.strings.scannedDocumentTitle(stamp);
  }

  Future<void> _loadDocument() async {
    try {
      final document = await _history.getDocument(_documentId);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        if (document == null) return;
        _document = document;
        _documentTitle = document.title;
        _source = document.source;
        _receiptData = document.receiptData;
        _smartData = document.smartData;
        _lockHash = document.lockCodeHash;
        if (document.imagePaths.isNotEmpty) {
          _imagePaths = List<String>.of(document.imagePaths);
        }
        _sourceImagePaths = List<String>.of(document.effectiveSourceImagePaths);
        // Restore the saved filter state before the compare button is built.
        _restoreFilters(document.imageFilters);
        if (document.extractedTexts.isNotEmpty) {
          _texts = List<String>.of(document.extractedTexts);
        }
        while (_texts.length < _imagePaths.length) {
          _texts.add('');
        }
      });
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<SavedOcrDocument?> _persistNewDocument({bool force = false}) async {
    if (_document != null && !force) return _document;
    if (_imagePaths.isEmpty && !_hasText) return null;
    try {
      final saved = await _history.saveDocument(
        id: _documentId,
        title: _documentTitle,
        source: _source,
        imagePaths: _imagePaths,
        extractedTexts: _texts,
        receiptData: _receiptData,
        smartData: _smartData,
      );
      if (mounted) {
        setState(() {
          _document = saved;
          _imagePaths = List<String>.of(saved.imagePaths);
          _sourceImagePaths = List<String>.of(saved.imagePaths);
          _lockHash = saved.lockCodeHash;
          while (_texts.length < _imagePaths.length) {
            _texts.add('');
          }
        });
      } else {
        _document = saved;
        _sourceImagePaths = List<String>.of(saved.imagePaths);
      }
      return saved;
    } catch (_) {
      return null;
    }
  }

  /// Persists the current page texts. Returns false (instead of throwing) on a
  /// storage failure so callers can surface a localized error and clear their
  /// busy state.
  Future<bool> _saveTexts() async {
    try {
      final document = _document ?? await _persistNewDocument();
      if (document == null) return false;
      final updated = await _history.updateTexts(
        document.id,
        _texts,
        receiptData: _receiptData,
        smartData: _smartData,
      );
      if (updated == null) return false;
      if (mounted) setState(() => _document = updated);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _toggleSaved() async {
    if (_isBusy) return;
    final strings = context.strings;
    setState(() => _isBusy = true);
    try {
      final document = _document ?? await _persistNewDocument();
      if (!mounted) return;
      if (document == null) {
        AppSnack.show(context, strings.saveFailed, error: true);
        return;
      }
      final updated = await _history.setSaved(document.id, !document.isSaved);
      if (!mounted) return;
      if (updated == null) {
        AppSnack.show(context, strings.saveFailed, error: true);
        return;
      }
      setState(() => _document = updated);
      AppSnack.show(
        context,
        updated.isSaved ? strings.savedToLibrary : strings.removedFromSaved,
      );
    } catch (_) {
      if (mounted) AppSnack.show(context, strings.saveFailed, error: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<bool> _ensureUnlocked() async {
    if (!_isLocked || _unlockedForSession) return true;
    if (_isUnlocking) return false;
    _isUnlocking = true;
    try {
      final valid = await verifyCodeHash(context, _lockHash);
      if (valid && mounted) {
        setState(() => _unlockedForSession = true);
      }
      return valid;
    } finally {
      _isUnlocking = false;
    }
  }

  Future<void> _editPage(int index) async {
    if (_isBusy || !await _ensureUnlocked()) return;
    if (!mounted) return;
    final strings = context.strings;
    var draftText = _texts[index];
    final result = await showGlassDialog<String>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: Text('${strings.editPageText} · ${index + 1}'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: TextFormField(
            initialValue: _texts[index],
            autofocus: true,
            minLines: 8,
            maxLines: 16,
            textAlignVertical: TextAlignVertical.top,
            onChanged: (value) => draftText = value,
            decoration: InputDecoration(
              hintText: strings.noTextYet,
              alignLabelWithHint: true,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, draftText),
            child: Text(strings.save),
          ),
        ],
      ),
    );
    if (result == null || !mounted) return;

    setState(() => _texts[index] = result);
    final saved = await _saveTexts();
    if (!mounted) return;
    AppSnack.show(
      context,
      saved ? strings.changesSaved : strings.saveFailed,
      error: !saved,
    );
  }

  Future<void> _applyPageFilter(int index, DocumentImageFilter filter) async {
    if (_isBusy || _isFiltering || index >= _sourceImagePaths.length) return;
    if (!await _ensureUnlocked()) return;
    if (!mounted) return;
    setState(() => _isFiltering = true);

    try {
      final sourcePath = _sourceImagePaths[index];
      final sourceBytes = await readAppFileBytes(sourcePath);
      final filtered = applyDocumentImageFilter(
        sourceBytes: sourceBytes,
        filter: filter,
      );
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final name = appFileName(sourcePath);
      final dot = name.lastIndexOf('.');
      final stem = dot > 0 ? name.substring(0, dot) : name;
      final extension = dot > 0 ? name.substring(dot) : '.jpg';
      final newPath = '$sourcePath.filter-${filter.name}-$stamp$extension';
      await storeAppFileBytes(
        newPath,
        filtered,
        name: '${stem}_${filter.name}$extension',
      );

      final paths = List<String>.of(_imagePaths);
      paths[index] = newPath;
      final document = _document ?? await _persistNewDocument();
      if (document == null) {
        throw StateError('The document could not be saved.');
      }
      final sourcePaths = List<String>.of(document.effectiveSourceImagePaths);
      while (sourcePaths.length <= index) {
        sourcePaths.add(_sourceImagePaths[index]);
      }
      final filterNames = _pageFilterNames();
      while (filterNames.length <= index) {
        filterNames.add(DocumentImageFilter.original.name);
      }
      filterNames[index] = filter.name;
      final updated = await _history.updateDocument(
        document.copyWith(
          imagePaths: paths,
          sourceImagePaths: sourcePaths,
          imageFilters: filterNames,
        ),
      );
      if (!mounted) return;
      setState(() {
        _imagePaths = paths;
        _sourceImagePaths = sourcePaths;
        _filters[index] = filter;
        _document = updated ?? document;
      });
      AppSnack.show(context, context.strings.filterApplied);
    } catch (_) {
      if (mounted) {
        AppSnack.show(context, context.strings.filterFailed, error: true);
      }
    } finally {
      if (mounted) setState(() => _isFiltering = false);
    }
  }

  Future<void> _showPageFilterSheet(int index) async {
    if (!await _ensureUnlocked() || !mounted) return;
    final strings = context.strings;
    final colors = context.colors;
    final current = _filters[index] ?? DocumentImageFilter.original;
    final selected = await showModalBottomSheet<DocumentImageFilter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: colors.surfaceElevated,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '${strings.documentFilters} · ${strings.page} ${index + 1}',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final filter in DocumentImageFilter.values)
                      ChoiceChip(
                        label: Text(filter.label(strings)),
                        selected: filter == current,
                        showCheckmark: false,
                        onSelected: (_) =>
                            Navigator.of(sheetContext).pop(filter),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  current.description(strings),
                  style: TextStyle(color: colors.textSecondary, fontSize: 12.5),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (selected != null) await _applyPageFilter(index, selected);
  }

  /// Shows the untouched source beside the filtered image so a user can judge
  /// whether a filter helped before exporting or re-running OCR.
  Future<void> _showImageComparison(int index) async {
    if (index >= _sourceImagePaths.length || index >= _imagePaths.length) {
      return;
    }
    if (!await _ensureUnlocked() || !mounted) return;
    final strings = context.strings;
    final colors = context.colors;

    Widget side(String path, String label) {
      return Expanded(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                color: colors.primary,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 230,
                width: double.infinity,
                color: colors.surfaceElevated,
                child: AppImage(
                  path: path,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        strings.fileMissing,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: Directionality.of(dialogContext),
        child: AlertDialog(
          backgroundColor: colors.surfaceElevated,
          title: Text(strings.compareImages),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  strings.compareImagesHint,
                  style: TextStyle(color: colors.textSecondary, fontSize: 11),
                ),
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    side(_sourceImagePaths[index], strings.originalImage),
                    const SizedBox(width: 10),
                    side(_imagePaths[index], strings.processedImage),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(strings.close),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyPage(int index) async {
    if (!await _ensureUnlocked()) return;
    if (!mounted) return;
    final text = _texts[index].trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) AppSnack.show(context, context.strings.copiedText);
  }

  Future<void> _extractOcr({int? page}) async {
    if (_isBusy || !_hasImages) return;
    final strings = context.strings;
    if (!AppConfig.isOcrConfigured) {
      if (mounted) {
        AppSnack.show(context, strings.ocrNotConfigured, error: true);
      }
      return;
    }
    // Claim the busy flag before any dialog so a second tap cannot start a
    // duplicate extraction while the code/confirm dialog is open.
    setState(() => _isBusy = true);
    try {
      if (!await _ensureUnlocked()) return;
      if (!mounted) return;

      if (page == null && _hasText) {
        final confirmed = await showConfirmDialog(
          context,
          title: strings.reExtractOcr,
          message: strings.reExtractConfirm,
          confirmLabel: strings.extractOcr,
          destructive: false,
        );
        if (!confirmed) return;
      }

      final errors = <String>[];
      final indexes = page == null
          ? List<int>.generate(_imagePaths.length, (index) => index)
          : <int>[page];

      for (final index in indexes) {
        if (index >= _imagePaths.length) continue;
        try {
          final result = await _ocr.extract(
            appFileFromPath(_imagePaths[index]),
          );
          if (!mounted) return;
          setState(() {
            while (_texts.length <= index) {
              _texts.add('');
            }
            _texts[index] = result.text;
            // Only overwrite a stored receipt when this page actually was one,
            // so re-scanning a non-receipt page cannot erase the financial data.
            if (result.receipt != null) _receiptData = result.receipt;
            // Gemini does not return the local image fingerprint. Keep the one
            // computed when the document was first scanned, otherwise duplicate
            // detection would silently lose the image signal on re-extraction.
            final previousHash = _smartData?['image_hash'];
            final nextSmart = result.smartData == null
                ? (_smartData == null
                      ? <String, dynamic>{}
                      : Map<String, dynamic>.from(_smartData!))
                : Map<String, dynamic>.from(result.smartData!);
            if (previousHash != null) {
              nextSmart.putIfAbsent('image_hash', () => previousHash);
            }
            _smartData = nextSmart;
          });
        } on Failure catch (failure) {
          errors.add(failure.message);
        } catch (_) {
          errors.add(strings.ocrPageFailure(index + 1));
        }
      }

      if (!await _saveTexts() && mounted) {
        errors.add(strings.saveFailed);
      }
      if (!mounted) return;
      if (errors.isNotEmpty) {
        AppSnack.show(context, errors.first, error: true);
      } else {
        AppSnack.show(context, strings.resultSaved);
      }
    } catch (_) {
      if (mounted) AppSnack.show(context, strings.operationFailed, error: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _toggleLock() async {
    if (_isBusy || _isLoading) return;
    final strings = context.strings;
    // Disable the lock button while its code dialog is open so a second tap
    // cannot queue a second dialog or a duplicate write.
    setState(() => _isBusy = true);
    try {
      if (_isLocked) {
        if (!await verifyCodeHash(context, _lockHash)) return;
        await _persistNewDocument(force: false);
        final updated = await _history.setLockCode(_documentId, null);
        if (!mounted) return;
        if (!updated) {
          AppSnack.show(context, strings.saveFailed, error: true);
          return;
        }
        setState(() {
          _lockHash = null;
          _unlockedForSession = false;
          _document = _document?.copyWith(clearLockCodeHash: true);
        });
        AppSnack.show(context, strings.fileUnlocked);
        return;
      }

      final code = await showCodeDialog(
        context,
        title: strings.addCode,
        message: strings.lockConfirm,
        confirm: true,
      );
      if (code == null) return;
      await _persistNewDocument(force: false);
      final hash = const DocumentLockService().generateHash(code);
      final updated = await _history.setLockCode(_documentId, hash);
      if (!mounted) return;
      if (!updated) {
        AppSnack.show(context, strings.saveFailed, error: true);
        return;
      }
      setState(() {
        _lockHash = hash;
        _unlockedForSession = true;
        _document = _document?.copyWith(lockCodeHash: hash);
      });
      AppSnack.show(context, strings.fileLocked);
    } catch (_) {
      if (mounted) AppSnack.show(context, strings.saveFailed, error: true);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _exportText(DocumentTextFormat format) async {
    if (_isExporting) return;
    final strings = context.strings;
    if (!_hasText) {
      AppSnack.show(context, strings.exportEmptyText, error: true);
      return;
    }
    if (!await _ensureUnlocked()) return;
    if (!mounted) return;
    setState(() => _isExporting = true);
    try {
      await _persistNewDocument(force: false);
      final saved = await _export.exportTextDocument(
        text: _combinedText,
        fileName: sanitizeFileName(_documentTitle),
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
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportImagesPdf() async {
    if (_isExporting) return;
    final strings = context.strings;
    if (!_hasImages) {
      AppSnack.show(context, strings.noImages, error: true);
      return;
    }
    if (!await _ensureUnlocked()) return;
    if (!mounted) return;
    setState(() => _isExporting = true);
    try {
      final saved = await _export.exportScannedPagesToPdf(
        imagePaths: _imagePaths,
        fileName: sanitizeFileName(_documentTitle),
        dialogTitle: strings.exportImagesPdf,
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
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportImage(int index, ScanImageFormat format) async {
    if (_isExporting || index >= _imagePaths.length) return;
    final strings = context.strings;
    if (!await _ensureUnlocked()) return;
    if (!mounted) return;
    final extension = format == ScanImageFormat.jpg ? 'jpg' : 'png';
    setState(() => _isExporting = true);
    try {
      final saved = await _export.exportScanImage(
        imagePath: _imagePaths[index],
        fileName: '${sanitizeFileName(_documentTitle)}_${index + 1}.$extension',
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
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final aiFinancial = _receiptData == null
        ? FinancialReport.empty
        : AiReceiptParser.parse(_receiptData!);
    final financial = aiFinancial.hasValues
        ? aiFinancial
        : FinancialCalculator.analyze(_texts.join('\n'));

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: GlassAppBar(
        title: Text(
          _documentTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            onPressed: _isBusy || _isLoading ? null : _toggleLock,
            tooltip: _isLocked ? strings.unlockFile : strings.lockFile,
            icon: Icon(
              _isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
              color: _isLocked ? colors.secondary : colors.textSecondary,
            ),
          ),
          PopupMenuButton<String>(
            enabled: !_isExporting,
            tooltip: strings.exportMenu,
            icon: Icon(Icons.download_rounded, color: colors.primary),
            onSelected: (value) {
              switch (value) {
                case 'txt':
                  _exportText(DocumentTextFormat.txt);
                  break;
                case 'doc':
                  _exportText(DocumentTextFormat.doc);
                  break;
                case 'pdf_text':
                  _exportText(DocumentTextFormat.pdf);
                  break;
                case 'pdf_images':
                  _exportImagesPdf();
                  break;
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem<String>(
                value: 'txt',
                enabled: _hasText,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.text_snippet_outlined),
                  title: Text(strings.exportTxt),
                ),
              ),
              PopupMenuItem<String>(
                value: 'doc',
                enabled: _hasText,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.description_outlined),
                  title: Text(strings.exportDoc),
                ),
              ),
              PopupMenuItem<String>(
                value: 'pdf_text',
                enabled: _hasText,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.picture_as_pdf_outlined),
                  title: Text(strings.exportTextPdf),
                ),
              ),
              PopupMenuItem<String>(
                value: 'pdf_images',
                enabled: _hasImages,
                child: ListTile(
                  dense: true,
                  leading: const Icon(Icons.collections_bookmark_outlined),
                  title: Text(strings.exportImagesPdf),
                ),
              ),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                _summaryCard(context),
                if (!_textHidden) ...[
                  const SizedBox(height: 12),
                  SmartReviewCard(
                    data: SmartDocumentData.from(
                      smartData: _smartData,
                      receiptData: _receiptData,
                    ),
                  ),
                ],
                if (financial.hasValues && !_textHidden) ...[
                  const SizedBox(height: 12),
                  FinancialSummaryCard(report: financial),
                ],
                if (_isExporting || _isBusy) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: colors.primary,
                      backgroundColor: colors.surfaceElevated,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (_pageCount == 0)
                  AppEmptyState(
                    icon: Icons.document_scanner_outlined,
                    title: strings.noImages,
                    message: strings.nothingHere,
                  )
                else
                  for (var index = 0; index < _pageCount; index++)
                    _pageSection(context, index),
              ],
            ),
    );
  }

  Widget _summaryCard(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final sourceColor = _source == 'ocr' ? colors.primary : colors.secondary;

    return SurfaceCard(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              GradientIcon(
                icon: _source == 'ocr'
                    ? Icons.text_snippet_rounded
                    : Icons.document_scanner_rounded,
                size: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _source == 'ocr' ? strings.ocrSource : strings.scanSource,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 5,
                      children: [
                        PillBadge(
                          label: strings.pagesCount(_pageCount),
                          color: colors.primary,
                          icon: Icons.layers_rounded,
                        ),
                        PillBadge(
                          label: _isLocked
                              ? strings.documentLocked
                              : strings.unlocked,
                          color: _isLocked ? colors.secondary : sourceColor,
                          icon: _isLocked
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                        ),
                        PillBadge(
                          label: _isSaved ? strings.saved : strings.historyOnly,
                          color: _isSaved
                              ? colors.secondary
                              : colors.textSecondary,
                          icon: _isSaved
                              ? Icons.bookmark_rounded
                              : Icons.history_rounded,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_isLocked) ...[
            const SizedBox(height: 12),
            InfoBanner(
              icon: Icons.lock_rounded,
              text: _textHidden
                  ? strings.lockedContentMessage
                  : strings.editLockedHint,
              color: colors.secondary,
            ),
            if (_textHidden && _hasText) ...[
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                onPressed: () => _ensureUnlocked(),
                icon: const Icon(Icons.lock_open_rounded, size: 18),
                label: Text(strings.unlockToView),
              ),
            ],
          ],
          if (!AppConfig.isOcrConfigured) ...[
            const SizedBox(height: 12),
            InfoBanner(
              icon: Icons.key_off_rounded,
              text: strings.ocrNotConfigured,
              color: colors.warning,
            ),
          ],
          const SizedBox(height: 13),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isBusy || !_hasImages
                      ? null
                      : () => _extractOcr(),
                  icon: _isBusy
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_rounded, size: 19),
                  label: Text(
                    _hasText ? strings.reExtractOcr : strings.extractOcr,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 9),
              OutlinedButton.icon(
                onPressed: _isExporting ? null : () => _exportImagesPdf(),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: Text(strings.pdfShort),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_isSaved)
            OutlinedButton.icon(
              onPressed: _isBusy ? null : _toggleSaved,
              icon: const Icon(Icons.bookmark_remove_outlined, size: 18),
              label: Text(strings.removeFromSaved),
            )
          else ...[
            FilledButton.tonalIcon(
              onPressed: _isBusy ? null : _toggleSaved,
              icon: const Icon(Icons.bookmark_add_rounded, size: 19),
              label: Text(strings.saveFile),
            ),
            const SizedBox(height: 6),
            Text(
              strings.saveFileHint,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary, fontSize: 10.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _lockedTextPlaceholder(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.secondary.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(Icons.lock_rounded, color: colors.secondary, size: 26),
          const SizedBox(height: 8),
          Text(
            strings.lockedContentTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.lockedContentMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11.5,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => _ensureUnlocked(),
            icon: const Icon(Icons.lock_open_rounded, size: 17),
            label: Text(strings.unlockToView),
          ),
        ],
      ),
    );
  }

  Widget _lockedImagePlaceholder(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 160),
      decoration: BoxDecoration(
        color: colors.secondary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.secondary.withValues(alpha: 0.2)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.lock_rounded, color: colors.secondary, size: 30),
          const SizedBox(height: 8),
          Text(
            strings.lockedContentTitle,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              strings.lockedContentMessage,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 11.5,
                height: 1.45,
              ),
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.tonalIcon(
            onPressed: () => _ensureUnlocked(),
            icon: const Icon(Icons.lock_open_rounded, size: 17),
            label: Text(strings.unlockToView),
          ),
        ],
      ),
    );
  }

  Widget _pageSection(BuildContext context, int index) {
    final colors = context.colors;
    final strings = context.strings;
    final hasImage = index < _imagePaths.length;
    final text = index < _texts.length ? _texts[index] : '';

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${strings.page} ${index + 1}',
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const Spacer(),
              if (hasImage)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: strings.documentFilters,
                  onPressed: _isFiltering
                      ? null
                      : () => _showPageFilterSheet(index),
                  icon: _isFiltering
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.filter_alt_outlined,
                          size: 20,
                          color:
                              (_filters[index] ??
                                      DocumentImageFilter.original) ==
                                  DocumentImageFilter.original
                              ? colors.textSecondary
                              : colors.primary,
                        ),
                ),
              if (hasImage && !_textHidden && _canCompare(index))
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: strings.compareImages,
                  onPressed: () => _showImageComparison(index),
                  icon: Icon(
                    Icons.compare_arrows_rounded,
                    size: 20,
                    color: colors.primary,
                  ),
                ),
              if (hasImage && !_textHidden)
                PopupMenuButton<String>(
                  tooltip: strings.exportMenu,
                  icon: Icon(
                    Icons.image_outlined,
                    size: 20,
                    color: colors.textSecondary,
                  ),
                  onSelected: (value) => _exportImage(
                    index,
                    value == 'png' ? ScanImageFormat.png : ScanImageFormat.jpg,
                  ),
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      value: 'jpg',
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.image_outlined),
                        title: Text(strings.saveJpg),
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'png',
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.high_quality_outlined),
                        title: Text(strings.savePng),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (hasImage) ...[
            const SizedBox(height: 8),
            if (_textHidden)
              _lockedImagePlaceholder(context)
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  constraints: const BoxConstraints(
                    minHeight: 120,
                    maxHeight: 420,
                  ),
                  width: double.infinity,
                  color: colors.surfaceElevated,
                  child: AppImage(
                    path: _imagePaths[index],
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        strings.fileMissing,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: colors.textSecondary),
                      ),
                    ),
                  ),
                ),
              ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.text_snippet_outlined,
                size: 17,
                color: colors.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  strings.pageText,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (text.trim().isNotEmpty && !_textHidden)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: strings.copyText,
                  onPressed: () => _copyPage(index),
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: colors.textSecondary,
                  ),
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: strings.editPageText,
                onPressed: _isBusy ? null : () => _editPage(index),
                icon: Icon(
                  _isLocked && !_unlockedForSession
                      ? Icons.lock_outline_rounded
                      : Icons.edit_rounded,
                  size: 19,
                  color: colors.primary,
                ),
              ),
            ],
          ),
          if (_textHidden && text.trim().isNotEmpty)
            _lockedTextPlaceholder(context)
          else if (text.trim().isEmpty)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.noTextYet,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 12.2,
                      ),
                    ),
                  ),
                  if (hasImage)
                    TextButton(
                      onPressed: _isBusy
                          ? null
                          : () => _extractOcr(page: index),
                      child: Text(strings.extractOcr),
                    ),
                ],
              ),
            )
          else
            ExtractedTextCard(text: text, dense: true),
        ],
      ),
    );
  }
}
