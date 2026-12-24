import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../financial_calculator.dart';
import '../../receipt_ledger.dart';

class SmartDashboardCard extends StatelessWidget {
  final ReceiptLedger ledger;
  final int reminderCount;
  final VoidCallback onScan;
  final bool showScanAction;
  final VoidCallback onLedger;
  final VoidCallback onSearch;
  final VoidCallback onAnalytics;
  final VoidCallback onReminders;
  final VoidCallback onSummaries;
  final VoidCallback onDuplicates;
  final VoidCallback onCompare;

  const SmartDashboardCard({
    super.key,
    required this.ledger,
    required this.reminderCount,
    required this.onScan,
    this.showScanAction = true,
    required this.onLedger,
    required this.onSearch,
    required this.onAnalytics,
    required this.onReminders,
    required this.onSummaries,
    required this.onDuplicates,
    required this.onCompare,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final strings = context.strings;
    final currency = ledger.primaryCurrency();
    final total = ledger.totalFor(currency);
    final amount = currency == null || currency.isEmpty
        ? formatMoney(total)
        : '${formatMoney(total)} $currency';

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientIcon(
                icon: Icons.auto_awesome_rounded,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.smartDashboardTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      strings.smartDashboardSubtitle,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: [
                  colors.primary.withValues(alpha: 0.18),
                  colors.secondary.withValues(alpha: 0.08),
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              border: Border.all(color: colors.primary.withValues(alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.totalPurchases,
                  style: TextStyle(color: colors.textSecondary, fontSize: 11.5),
                ),
                const SizedBox(height: 5),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    amount,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.receiptsCount(ledger.receipts.length),
                  style: TextStyle(
                    color: colors.primary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final actionCount = showScanAction ? 4 : 3;
              final gap = (actionCount - 1) * 10;
              final width = constraints.maxWidth >= 420 || actionCount == 3
                  ? (constraints.maxWidth - gap) / actionCount
                  : (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  if (showScanAction)
                    _Action(
                      width: width,
                      icon: Icons.document_scanner_rounded,
                      label: strings.scanAction,
                      color: colors.primary,
                      onTap: onScan,
                    ),
                  _Action(
                    width: width,
                    icon: Icons.receipt_long_rounded,
                    label: strings.quickReceipts,
                    color: colors.success,
                    onTap: onLedger,
                  ),
                  _Action(
                    width: width,
                    icon: Icons.search_rounded,
                    label: strings.quickSearch,
                    color: colors.secondary,
                    onTap: onSearch,
                  ),
                  _Action(
                    width: width,
                    icon: Icons.insights_rounded,
                    label: strings.quickAnalytics,
                    color: colors.warning,
                    onTap: onAnalytics,
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          Text(
            strings.smartMoreTitle,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Material(
            color: Colors.transparent,
            child: Column(
              children: [
                if (reminderCount == 0)
                  _MoreAction(
                    icon: Icons.event_available_rounded,
                    label: strings.quickReminders,
                    color: colors.warning,
                    onTap: onReminders,
                  ),
                _MoreAction(
                  icon: Icons.summarize_outlined,
                  label: strings.documentSummariesTitle,
                  color: colors.primary,
                  onTap: onSummaries,
                ),
                _MoreAction(
                  icon: Icons.content_copy_outlined,
                  label: strings.duplicateCheckTitle,
                  color: colors.secondary,
                  onTap: onDuplicates,
                ),
                _MoreAction(
                  icon: Icons.compare_arrows_rounded,
                  label: strings.compareImages,
                  color: colors.success,
                  onTap: onCompare,
                ),
              ],
            ),
          ),
          if (reminderCount > 0) ...[
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onReminders,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: colors.warning.withValues(alpha: 0.08),
                  border: Border.all(
                    color: colors.warning.withValues(alpha: 0.22),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_rounded,
                      size: 18,
                      color: colors.warning,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        strings.remindersCount(reminderCount),
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_left,
                      size: 18,
                      color: colors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MoreAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _MoreAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Icon(Icons.chevron_left, size: 17, color: colors.textSecondary),
          ],
        ),
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final double width;
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _Action({
    required this.width,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SizedBox(
      width: width,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: colors.surfaceElevated.withValues(alpha: 0.6),
            border: Border.all(color: colors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
