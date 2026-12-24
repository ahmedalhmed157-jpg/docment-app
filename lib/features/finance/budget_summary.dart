import 'receipt_ledger.dart';

/// A read-only snapshot of how spending this calendar month compares to the
/// limit the user set. Like [ReceiptLedger], it owns no storage: it is
/// derived fresh from a ledger plus a limit, so it always matches whatever
/// documents currently exist (edited, deleted, or just scanned).
///
/// This works the same way on every platform (mobile and web) because it
/// only does arithmetic over [ReceiptLedger.receipts]; it has no dependency
/// on anything platform-specific.
class BudgetSummary {
  final double? limit;
  final double spent;
  final String? currency;
  final DateTime monthStart;
  final int daysLeftInMonth;

  const BudgetSummary({
    required this.limit,
    required this.spent,
    required this.currency,
    required this.monthStart,
    required this.daysLeftInMonth,
  });

  bool get hasLimit => limit != null && limit! > 0;

  /// 0..1+ (can exceed 1 when over budget). 0 when there is no limit.
  double get fraction => hasLimit ? (spent / limit!) : 0;

  double get remaining => hasLimit ? (limit! - spent) : 0;

  bool get isOver => hasLimit && spent > limit!;

  /// 0 (healthy), 80 (approaching) or 100 (over). Used both to color the
  /// card and to decide whether a *new* alert is due: an alert only fires
  /// the first time a given tier is reached for a given month.
  int get tier {
    if (!hasLimit) return 0;
    final percent = fraction * 100;
    if (percent >= 100) return 100;
    if (percent >= 80) return 80;
    return 0;
  }

  /// Stable per-month key ("2026-12") used to reset alert tracking when a
  /// new month starts.
  String get monthKey =>
      '${monthStart.year}-${monthStart.month.toString().padLeft(2, '0')}';

  static BudgetSummary compute({
    required ReceiptLedger ledger,
    required double? limit,
    DateTime? now,
  }) {
    final effectiveNow = now ?? DateTime.now();
    final monthStart = DateTime(effectiveNow.year, effectiveNow.month, 1);
    final nextMonthStart = DateTime(
      effectiveNow.year,
      effectiveNow.month + 1,
      1,
    );
    final today = DateTime(
      effectiveNow.year,
      effectiveNow.month,
      effectiveNow.day,
    );
    final daysLeft = nextMonthStart.difference(today).inDays;

    // Track the same currency SmartDashboardCard already uses for the
    // all-time total, so the two figures on the Scan tab never disagree
    // about which currency "the" total is in.
    final currency = ledger.primaryCurrency();
    var spent = 0.0;
    for (final receipt in ledger.receipts) {
      if (receipt.effectiveDate.isBefore(monthStart)) continue;
      if (receipt.effectiveDate.isAfter(effectiveNow)) continue;
      if (!receipt.matchesCurrency(currency ?? '')) continue;
      spent += receipt.total;
    }

    return BudgetSummary(
      limit: limit,
      spent: spent,
      currency: currency,
      monthStart: monthStart,
      daysLeftInMonth: daysLeft < 0 ? 0 : daysLeft,
    );
  }
}
