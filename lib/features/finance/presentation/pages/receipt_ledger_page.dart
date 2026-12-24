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

class ReceiptLedgerPage extends StatefulWidget {
  const ReceiptLedgerPage({super.key});

  @override
  State<ReceiptLedgerPage> createState() => _ReceiptLedgerPageState();
}

class _ReceiptLedgerPageState extends State<ReceiptLedgerPage> {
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

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final colors = context.colors;
    final ledger = ReceiptLedger.fromDocuments(_documents);
    final currency = ledger.primaryCurrency();

    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        title: Text(strings.ledgerTitle),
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
                title: strings.ledgerTitle,
                subtitle: strings.ledgerSubtitle,
                icon: Icons.receipt_long_rounded,
              ),
              const SizedBox(height: 14),
              SurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      strings.totalPurchases,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        currency == null || currency.isEmpty
                            ? formatMoney(ledger.totalFor(currency))
                            : '${formatMoney(ledger.totalFor(currency))} $currency',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      strings.receiptsCount(ledger.receipts.length),
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const AppSkeletonList(count: 3)
              else if (_loadError)
                SurfaceCard(
                  child: AppErrorState(
                    message: strings.loadFailed,
                    onRetry: _load,
                  ),
                )
              else if (ledger.receipts.isEmpty)
                SurfaceCard(
                  child: AppEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: strings.ledgerEmpty,
                    message: strings.ledgerEmptyHint,
                    compact: true,
                  ),
                )
              else
                for (final receipt in ledger.receipts)
                  _ReceiptCard(
                    receipt: receipt,
                    ledger: ledger,
                    onTap: () => DocumentActions.open(
                      context,
                      receipt.document,
                      onChanged: _load,
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReceiptCard extends StatelessWidget {
  final ReceiptRecord receipt;
  final ReceiptLedger ledger;
  final VoidCallback onTap;

  const _ReceiptCard({
    required this.receipt,
    required this.ledger,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final currency = receipt.currency ?? '';
    final total = currency.isEmpty
        ? formatMoney(receipt.total)
        : '${formatMoney(receipt.total)} $currency';

    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 12),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.storefront_outlined, size: 19, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      receipt.store,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${strings.purchaseDateLabel}: ${formatDate(receipt.effectiveDate)}',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  total,
                  style: TextStyle(
                    color: colors.secondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          if (receipt.lines.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceElevated.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: Column(
                children: [
                  for (final line in receipt.lines)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              line.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${formatMoney(line.lineTotal)}${currency.isEmpty ? '' : ' $currency'}',
                                style: TextStyle(
                                  color: colors.textPrimary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                line.unitPrice == null
                                    ? '${formatMoney(line.quantity)} ×'
                                    : '${formatMoney(line.quantity)} × ${formatMoney(line.unitPrice!)}',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ..._priceChangeRows(
                    receipt,
                    currency,
                    colors,
                    strings,
                    ledger,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _priceChangeRows(
    ReceiptRecord receipt,
    String currency,
    AppColors colors,
    AppStrings strings,
    ReceiptLedger ledger,
  ) {
    final rows = <Widget>[];
    for (final line in receipt.lines) {
      final change = ledger.historyFor(line.name)?.latestChange;
      if (change == null) continue;
      rows.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Icon(
                change.increased
                    ? Icons.trending_up_rounded
                    : Icons.trending_down_rounded,
                size: 14,
                color: change.increased ? colors.warning : colors.success,
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  '${line.name}: '
                  '${change.increased ? strings.priceUp : strings.priceDown} '
                  '${formatMoney(change.difference)}${currency.isEmpty ? '' : ' $currency'}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: change.increased ? colors.warning : colors.success,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return rows;
  }
}
