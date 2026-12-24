import 'package:flutter/material.dart';

import '../../../../core/localization/app_strings.dart';
import '../../../../core/notifications/app_notification_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common.dart';
import '../../budget_store.dart';
import '../../budget_summary.dart';
import '../../financial_calculator.dart';
import '../../receipt_ledger.dart';

/// Monthly budget card for the Scan tab dashboard.
///
/// It is entirely self-contained: it loads/saves its own limit and decides
/// for itself whether a new "near/over budget" alert is due, so adding it to
/// a screen is a single line (`BudgetCard(ledger: ledger)`) that touches
/// nothing else already there.
///
/// Cross-platform note: the limit lives in SharedPreferences (BudgetStore),
/// which already has a web implementation, and the alert is always shown
/// inside the app via [AppSnack] — that in-app alert is what makes the
/// feature actually work on web. [AppNotificationService] additionally
/// fires a real phone notification, but it quietly no-ops on web, so it is
/// only ever a bonus on top of the in-app alert, never the only signal.
class BudgetCard extends StatefulWidget {
  final ReceiptLedger ledger;

  const BudgetCard({super.key, required this.ledger});

  @override
  State<BudgetCard> createState() => _BudgetCardState();
}

class _BudgetCardState extends State<BudgetCard> {
  final BudgetStore _store = BudgetStore();
  double? _limit;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant BudgetCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The parent passes a freshly-computed ledger whenever its document list
    // changes. A changed receipt count is the cheap, reliable signal that
    // spending may have crossed a new tier and is worth re-checking.
    if (oldWidget.ledger.receipts.length != widget.ledger.receipts.length) {
      _checkAlert(_limit);
    }
  }

  Future<void> _load() async {
    final limit = await _store.getLimit();
    if (!mounted) return;
    setState(() {
      _limit = limit;
      _loading = false;
    });
    _checkAlert(limit);
  }

  Future<void> _checkAlert(double? limit) async {
    if (limit == null) return;
    final summary = BudgetSummary.compute(ledger: widget.ledger, limit: limit);
    if (summary.tier <= 0) return;
    final isNew = await _store.checkAndConsumeNewTier(
      summary.tier,
      month: summary.monthKey,
    );
    if (!isNew || !mounted) return;
    final strings = context.strings;
    final amount = _amount(summary.spent, summary.currency);
    final message = summary.tier >= 100
        ? strings.budgetOverLimitAlert(amount)
        : strings.budgetNearLimitAlert(amount);
    AppSnack.show(context, message, error: summary.tier >= 100);
    // Bonus on mobile only (this no-ops on web); the SnackBar above is the
    // part of the alert guaranteed to reach the user on every platform.
    AppNotificationService.instance.show(
      id: 1002,
      title: strings.appName,
      body: message,
    );
  }

  String _amount(double value, String? currency) {
    final text = formatMoney(value);
    return (currency == null || currency.isEmpty) ? text : '$text $currency';
  }

  Future<void> _editLimit() async {
    final strings = context.strings;
    final controller = TextEditingController(
      text: _limit == null ? '' : formatMoney(_limit!),
    );
    // Cancel pops with null; "remove limit" pops with -1 as a sentinel
    // (a real limit is always > 0, so the two can never be confused).
    final result = await showDialog<double>(
      context: context,
      builder: (dialogContext) {
        final colors = dialogContext.colors;
        return AlertDialog(
          backgroundColor: colors.surfaceElevated,
          title: Text(strings.budgetDialogTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                strings.budgetDialogNote,
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  hintText: strings.budgetDialogPlaceholder,
                ),
              ),
            ],
          ),
          actions: [
            if (_limit != null)
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, -1.0),
                child: Text(
                  strings.budgetClear,
                  style: TextStyle(color: colors.danger),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(strings.cancel),
            ),
            FilledButton(
              onPressed: () {
                // Reuses the same number parser the rest of the finance
                // feature relies on, so Arabic-Indic digits and thousand
                // separators work here too, not just when reading receipts.
                final parsed = FinancialCalculator.parseAmount(controller.text);
                if (parsed == null || parsed <= 0) return;
                Navigator.pop(dialogContext, parsed);
              },
              child: Text(strings.save),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (result == null || !mounted) return;
    final newLimit = result < 0 ? null : result;
    await _store.setLimit(newLimit);
    if (!mounted) return;
    setState(() => _limit = newLimit);
    if (newLimit != null) _checkAlert(newLimit);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SizedBox.shrink();
    final colors = context.colors;
    final strings = context.strings;
    final summary = BudgetSummary.compute(ledger: widget.ledger, limit: _limit);

    final tone = summary.tier >= 100
        ? colors.danger
        : summary.tier >= 80
        ? colors.warning
        : colors.primary;

    return SurfaceCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GradientIcon(
                icon: Icons.account_balance_wallet_rounded,
                size: 40,
                iconSize: 20,
                colorsOverride: summary.hasLimit ? [tone, tone] : null,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.budgetTitle,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      summary.hasLimit
                          ? strings.budgetDaysLeft(summary.daysLeftInMonth)
                          : strings.budgetSubtitlePrompt,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 11,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: _editLimit,
                tooltip: summary.hasLimit
                    ? strings.budgetEditLimit
                    : strings.budgetSetLimit,
                style: IconButton.styleFrom(
                  backgroundColor: colors.primary.withValues(alpha: 0.1),
                  foregroundColor: colors.primary,
                ),
                icon: Icon(
                  summary.hasLimit ? Icons.edit_outlined : Icons.add_rounded,
                  size: 18,
                ),
              ),
            ],
          ),
          if (summary.hasLimit) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: summary.fraction.clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: colors.surfaceElevated,
                color: tone,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.budgetSpentLabel,
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 10.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          _amount(summary.spent, summary.currency),
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      strings.budgetLimitLabel,
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _amount(summary.limit!, summary.currency),
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            PillBadge(
              label: summary.isOver
                  ? strings.budgetOverBy(
                      _amount(summary.spent - summary.limit!, summary.currency),
                    )
                  : strings.budgetRemaining(
                      _amount(summary.remaining, summary.currency),
                    ),
              color: tone,
              icon: summary.isOver
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
            ),
          ],
        ],
      ),
    );
  }
}
