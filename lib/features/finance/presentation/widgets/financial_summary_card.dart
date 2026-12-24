import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../../../core/widgets/glass.dart';
import '../../financial_calculator.dart';

/// Displays the total, tax, discount and the item breakdown that the
/// [FinancialCalculator] extracted from a receipt.
class FinancialSummaryCard extends StatelessWidget {
  final FinancialReport report;
  final bool compact;

  const FinancialSummaryCard({
    super.key,
    required this.report,
    this.compact = false,
  });

  String _amount(String value) {
    final currency = report.currency;
    return currency == null ? value : '$value $currency';
  }

  Future<void> _copyTotal(BuildContext context) async {
    final strings = context.strings;
    await Clipboard.setData(
      ClipboardData(text: _amount(formatMoney(report.total))),
    );
    if (context.mounted) AppSnack.show(context, strings.financialCopied);
  }

  void _showDetails(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    showGlassModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return SafeArea(
          child: FractionallySizedBox(
            heightFactor: 0.72,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calculate_rounded,
                        color: colors.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          strings.financialDetails,
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        _amount(formatMoney(report.total)),
                        style: TextStyle(
                          color: colors.primary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: colors.border),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                    itemCount: report.entries.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Row(
                            children: [
                              Text(
                                strings.financialEntries,
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${report.entries.length} '
                                '${strings.financialItems}',
                                style: TextStyle(
                                  color: colors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return _EntryTile(entry: report.entries[index - 1]);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    strings.financialHint,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 10.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!report.hasValues) return const SizedBox.shrink();

    final colors = context.colors;
    final strings = context.strings;
    final hasComputation =
        report.itemTotal > 0 || report.subtotal > 0 || report.tax > 0;

    return SurfaceCard(
      padding: EdgeInsets.all(compact ? 13 : 16),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          colors.primary.withValues(alpha: 0.09),
          colors.surface.withValues(alpha: 0.2),
        ],
      ),
      border: Border.all(color: colors.primary.withValues(alpha: 0.16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: colors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.calculate_rounded,
                  color: colors.primary,
                  size: 19,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.financialTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      strings.financialSubtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              if (report.hasDeclaration && hasComputation)
                Tooltip(
                  message: report.matchesDeclaration
                      ? strings.financialMatches
                      : strings.financialDiffers,
                  child: Icon(
                    report.matchesDeclaration
                        ? Icons.check_circle_rounded
                        : Icons.error_outline_rounded,
                    size: 18,
                    color: report.matchesDeclaration
                        ? colors.success
                        : colors.warning,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report.hasDeclaration
                          ? strings.financialDeclared
                          : strings.financialTotal,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _amount(formatMoney(report.total)),
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: compact ? 22 : 26,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ],
                ),
              ),
              if (report.hasDeclaration && hasComputation)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      strings.financialComputed,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 9.5,
                      ),
                    ),
                    Text(
                      _amount(formatMoney(report.computedTotal)),
                      style: TextStyle(
                        color: report.matchesDeclaration
                            ? colors.success
                            : colors.warning,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          if (report.itemTotal > 0 ||
              report.tax > 0 ||
              report.discount > 0 ||
              report.change != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (report.itemTotal > 0)
                  PillBadge(
                    label:
                        '${strings.financialSubtotal}: '
                        '${_amount(formatMoney(report.itemTotal))}',
                    color: colors.textSecondary,
                    icon: Icons.receipt_long_rounded,
                  ),
                if (report.tax > 0)
                  PillBadge(
                    label:
                        '${strings.financialTax}: '
                        '${_amount(formatMoney(report.tax))}',
                    color: colors.warning,
                    icon: Icons.percent_rounded,
                  ),
                if (report.discount > 0)
                  PillBadge(
                    label:
                        '${strings.financialDiscount}: '
                        '${_amount(formatMoney(report.discount))}',
                    color: colors.success,
                    icon: Icons.remove_circle_outline_rounded,
                  ),
                if (report.change != null)
                  PillBadge(
                    label:
                        '${strings.financialChange}: '
                        '${_amount(formatMoney(report.change!))}',
                    color: colors.secondary,
                    icon: Icons.payments_outlined,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 11),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showDetails(context),
                  icon: const Icon(Icons.receipt_long_outlined, size: 17),
                  label: Text(
                    strings.financialDetails,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => _copyTotal(context),
                tooltip: strings.financialCopy,
                style: IconButton.styleFrom(
                  backgroundColor: colors.primary.withValues(alpha: 0.1),
                  foregroundColor: colors.primary,
                ),
                icon: const Icon(Icons.copy_rounded, size: 18),
              ),
            ],
          ),
          if (!compact) ...[
            const SizedBox(height: 6),
            Text(
              strings.financialHint,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 9.5,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  final FinancialEntry entry;

  const _EntryTile({required this.entry});

  IconData get _icon => switch (entry.type) {
    FinancialEntryType.item => Icons.receipt_long_rounded,
    FinancialEntryType.subtotal => Icons.summarize_outlined,
    FinancialEntryType.total => Icons.functions_rounded,
    FinancialEntryType.tax => Icons.percent_rounded,
    FinancialEntryType.discount => Icons.remove_circle_outline_rounded,
    FinancialEntryType.change => Icons.payments_outlined,
  };

  Color _tone(AppColors colors) => switch (entry.type) {
    FinancialEntryType.item => colors.primary,
    FinancialEntryType.subtotal => colors.textSecondary,
    FinancialEntryType.total => colors.primary,
    FinancialEntryType.tax => colors.warning,
    FinancialEntryType.discount => colors.success,
    FinancialEntryType.change => colors.secondary,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final tone = _tone(colors);
    final typeLabel = switch (entry.type) {
      FinancialEntryType.item => null,
      FinancialEntryType.subtotal => strings.financialSubtotal,
      FinancialEntryType.total => strings.financialTotal,
      FinancialEntryType.tax => strings.financialTax,
      FinancialEntryType.discount => strings.financialDiscount,
      FinancialEntryType.change => strings.financialChange,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          Icon(_icon, size: 17, color: tone),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (typeLabel != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: PillBadge(label: typeLabel, color: tone),
                      ),
                  ],
                ),
                if (entry.expression != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${strings.financialOperation}: ${entry.expression}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatMoney(entry.value),
            style: TextStyle(
              color: tone,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
