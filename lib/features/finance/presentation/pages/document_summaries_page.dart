import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../smart_document_data.dart';

class DocumentSummariesPage extends StatefulWidget {
  const DocumentSummariesPage({super.key});

  @override
  State<DocumentSummariesPage> createState() => _DocumentSummariesPageState();
}

class _DocumentSummariesPageState extends State<DocumentSummariesPage> {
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

  Future<void> _open(SavedOcrDocument document) async {
    await DocumentActions.open(context, document, onChanged: _load);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    // Locked documents stay out of every smart view until they are unlocked.
    final entries = _documents
        .where((document) => !document.isDeleted && !document.isLocked)
        .map(
          (document) => (
            document: document,
            data: SmartDocumentData.from(
              smartData: document.smartData,
              receiptData: document.receiptData,
            ),
          ),
        )
        .where(
          (entry) => entry.data.summary != null || entry.data.dates.isNotEmpty,
        )
        .toList(growable: false);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.documentSummariesTitle),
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
                title: strings.summaryTitle,
                subtitle: strings.documentSummariesHint,
                icon: Icons.summarize_outlined,
              ),
              const SizedBox(height: 14),
              if (_loading)
                const AppSkeletonList(count: 3)
              else if (_loadError)
                SurfaceCard(
                  child: AppErrorState(
                    message: strings.loadFailed,
                    onRetry: _load,
                  ),
                )
              else if (entries.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.summarize_outlined,
                    title: strings.documentSummariesEmpty,
                    message: strings.documentSummariesHint,
                    compact: true,
                  ),
                )
              else
                for (final entry in entries)
                  SurfaceCard(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.description_outlined,
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                entry.document.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (entry.data.summary != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            entry.data.summary!,
                            style: TextStyle(
                              color: colors.textSecondary,
                              fontSize: 12.5,
                              height: 1.5,
                            ),
                          ),
                        ],
                        if (entry.data.purchaseDate != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${strings.purchaseDateLabel}: ${formatDate(entry.data.purchaseDate!)}',
                            style: TextStyle(
                              color: colors.primary,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        for (final date in entry.data.dates) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.event_outlined,
                                size: 15,
                                color: colors.warning,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${date.label} — ${formatDate(date.date)}',
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 10),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: () => _open(entry.document),
                            icon: const Icon(
                              Icons.open_in_new_rounded,
                              size: 16,
                            ),
                            label: Text(strings.openDocument),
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
