import 'package:shared_preferences/shared_preferences.dart';

/// Stores the user's monthly spending limit and remembers which alert tier
/// was last shown, so the same "you're near/over budget" alert does not
/// repeat every time the Scan tab reloads.
///
/// Uses SharedPreferences, exactly like ReminderStore elsewhere in this
/// feature: the `shared_preferences` plugin already has a web implementation
/// (backed by browser storage), so this store needs no io/web split to work
/// on both platforms.
class BudgetStore {
  static const String _limitKey = 'smart.budget.limit';
  static const String _alertMonthKey = 'smart.budget.alertMonth';
  static const String _alertTierKey = 'smart.budget.alertTier';

  Future<double?> getLimit() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final value = preferences.getDouble(_limitKey);
      return (value != null && value > 0) ? value : null;
    } catch (_) {
      // Storage can be unavailable (tests, private browsing); treat it the
      // same as "no limit set" rather than breaking the dashboard.
      return null;
    }
  }

  /// Pass null (or a non-positive value) to remove the limit.
  Future<void> setLimit(double? value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (value == null || value <= 0) {
        await preferences.remove(_limitKey);
      } else {
        await preferences.setDouble(_limitKey, value);
      }
    } catch (_) {
      // Best-effort; the UI already reflects the chosen value this session.
    }
  }

  /// Returns true the first time [tier] (80 or 100) is reached for [month]
  /// (a "yyyy-MM" key) and records it. Returns false for a tier already
  /// alerted this month, so callers can show an alert only on the actual
  /// transition rather than on every reload.
  Future<bool> checkAndConsumeNewTier(int tier, {required String month}) async {
    if (tier <= 0) return false;
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedMonth = preferences.getString(_alertMonthKey);
      final storedTier = storedMonth == month
          ? (preferences.getInt(_alertTierKey) ?? 0)
          : 0;
      if (tier <= storedTier) return false;
      await preferences.setString(_alertMonthKey, month);
      await preferences.setInt(_alertTierKey, tier);
      return true;
    } catch (_) {
      return false;
    }
  }
}
