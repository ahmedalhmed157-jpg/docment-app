import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../ai_receipt_parser.dart';
import '../../financial_calculator.dart';
import '../../receipt_duplicate_detector.dart';
import '../../smart_document_data.dart';

class DuplicatesPage extends StatefulWidget {
  const DuplicatesPage({super.key});

  @override
  State<DuplicatesPage> createState() => _DuplicatesPageState();
}

class _DuplicatesPageState extends State<DuplicatesPage> {
  static const DocumentHistoryService _history = DocumentHistoryService();

  List<SavedOcrDocument> _documents = const <SavedOcrDocument>[];
  bool _loading = true;
  bool _loadError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final documents = await _history.getDocuments();
      if (!mounted) return;
      setState(() {
        _documents = documents;
        _loading = false;
        _loadError = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = true;
        });
      }
    }
  }

  /// Groups saved receipts by the same local fingerprint used when scanning a
  /// new receipt. Locked and deleted documents never take part in the check.
  Map<String, List<SavedOcrDocument>> _groups() {
    final groups = <String, List<SavedOcrDocument>>{};
    for (final document in _documents) {
      if (document.isDeleted || document.isLocked) continue;
      final report = document.receiptData != null
          ? AiReceiptParser.parse(document.receiptData!)
          : FinancialCalculator.analyze(document.combinedText);
      if (!report.hasValues) continue;
      final smart = SmartDocumentData.from(
        smartData: document.smartData,
        receiptData: document.receiptData,
      );
      // Keep this in sync with ReceiptDuplicateDetector.find(): the
      // fingerprint must depend only on the receipt's own content, not on
      // document.title/createdAt (when this copy happened to be saved), or
      // two identical receipts with no readable store/date would never be
      // grouped together.
      final fingerprint = ReceiptDuplicateDetector.fingerprint(
        store: smart.store,
        purchaseDate: smart.purchaseDate,
        total: report.total,
        currency: report.currency,
        itemNames: ReceiptDuplicateDetector.namesFromReceiptData(
          document.receiptData,
        ),
      );
      groups.putIfAbsent(fingerprint, () => <SavedOcrDocument>[]).add(document);
    }
    groups.removeWhere((key, value) => value.length < 2);
    return groups;
  }

  Future<void> _open(SavedOcrDocument document) async {
    await DocumentActions.open(context, document, onChanged: _load);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final groups = _groups().values.toList(growable: false);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.duplicateCheckTitle),
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
            children: [
              AppPageHeader(
                title: strings.duplicateTitle,
                subtitle: strings.duplicateCheckHint,
                icon: Icons.content_copy_outlined,
              ),
              const SizedBox(height: 14),
              if (_loading)
                const AppSkeletonList(count: 2)
              else if (_loadError)
                SurfaceCard(
                  child: AppErrorState(
                    message: strings.loadFailed,
                    onRetry: _load,
                  ),
                )
              else if (groups.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.verified_outlined,
                    title: strings.duplicateCheckEmpty,
                    message: strings.duplicateCheckHint,
                    compact: true,
                  ),
                )
              else
                for (final group in groups)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.content_copy_outlined,
                              size: 18,
                              color: colors.warning,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              strings.duplicateEvidenceFingerprint,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        for (final document in group)
                          Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.receipt_long_outlined,
                                size: 18,
                                color: colors.primary,
                              ),
                              title: Text(
                                document.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: TextButton(
                                onPressed: () => _open(document),
                                child: Text(strings.openDocument),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              const SizedBox(height: 10),
              InfoBanner(
                icon: Icons.lock_outline_rounded,
                text: strings.localOnlyHint,
                color: colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
