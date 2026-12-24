import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/common.dart';
import '../../../document_history/data/document_history_service.dart';
import '../../../document_history/data/saved_ocr_document.dart';
import '../../../document_history/presentation/document_actions.dart';
import '../../financial_calculator.dart';
import '../../receipt_ledger.dart';

class PriceInsightsPage extends StatefulWidget {
  const PriceInsightsPage({super.key});

  @override
  State<PriceInsightsPage> createState() => _PriceInsightsPageState();
}

class _PriceInsightsPageState extends State<PriceInsightsPage> {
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

  Future<void> _openPoint(String documentId) async {
    final document = await _history.getDocument(documentId);
    if (!mounted || document == null) return;
    await DocumentActions.open(context, document, onChanged: _load);
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final ledger = ReceiptLedger.fromDocuments(_documents);
    final histories = ledger.priceHistories.values.toList()
      ..sort((a, b) {
        final first = a.latestChange?.percentage.abs() ?? 0;
        final second = b.latestChange?.percentage.abs() ?? 0;
        return second.compareTo(first);
      });

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: Text(strings.priceChangesTitle),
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
                title: strings.quickAnalytics,
                subtitle: strings.priceChangesHint,
                icon: Icons.insights_rounded,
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
              else if (histories.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.insights_outlined,
                    title: strings.priceChangesEmpty,
                    message: strings.priceChangesHint,
                    compact: true,
                  ),
                )
              else
                for (final history in histories)
                  _HistoryCard(
                    history: history,
                    strings: strings,
                    colors: colors,
                    onPointTap: _openPoint,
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

class _HistoryCard extends StatelessWidget {
  final PriceHistory history;
  final AppStrings strings;
  final AppColors colors;
  final Future<void> Function(String documentId) onPointTap;

  const _HistoryCard({
    required this.history,
    required this.strings,
    required this.colors,
    required this.onPointTap,
  });

  @override
  Widget build(BuildContext context) {
    final change = history.latestChange;
    final current = history.points.last.unitPrice;
    final color = change == null
        ? colors.primary
        : change.increased
        ? colors.warning
        : colors.success;

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.shopping_bag_outlined,
                size: 18,
                color: colors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  history.displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  formatMoney(current),
                  style: TextStyle(
                    color: color,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (change == null)
            Text(
              strings.priceNoHistory,
              style: TextStyle(color: colors.textSecondary, fontSize: 11),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                PillBadge(
                  label:
                      '${change.increased ? strings.priceUp : strings.priceDown} '
                      '${formatMoney(change.difference)}',
                  color: color,
                  icon: change.increased
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                ),
                if (change.hasPercentage)
                  PillBadge(
                    label:
                        '${strings.pricePercent}: ${change.percentage.toStringAsFixed(1)}%',
                    color: color,
                  ),
                PillBadge(
                  label:
                      '${strings.previousPriceLabel}: ${formatMoney(change.from)}',
                  color: colors.textSecondary,
                ),
              ],
            ),
          const SizedBox(height: 10),
          Text(
            strings.priceHistoryTitle,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          for (final point in history.points.reversed)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.circle,
                size: 8,
                color: point.unitPrice == current ? color : colors.border,
              ),
              title: Text(
                '${formatMoney(point.unitPrice)} · ${formatDate(point.date)}',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: point.unitPrice == current
                      ? FontWeight.w800
                      : FontWeight.w500,
                ),
              ),
              subtitle: Text(
                point.documentTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: colors.textSecondary, fontSize: 10),
              ),
              trailing: IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: strings.documentTitle,
                onPressed: () => onPointTap(point.documentId),
                icon: Icon(
                  Icons.open_in_new_rounded,
                  size: 16,
                  color: colors.primary,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
