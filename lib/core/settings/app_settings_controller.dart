import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../localization/app_strings.dart';
import '../platform/app_file.dart';
import '../platform/avatar_store.dart';

/// Holds the user's profile and display preferences. The values are persisted
/// locally so the app remembers the name, avatar, language and theme.
///
/// Setters only change in-memory state after the value has been persisted, and
/// return false when persistence fails so callers can surface the failure.
class AppSettingsController extends ChangeNotifier {
  static const String _nameKey = 'settings.user_name';
  static const String _avatarKey = 'settings.avatar_path';
  static const String _themeKey = 'settings.theme_mode';
  static const String _languageKey = 'settings.language';
  static const AvatarStore _avatarStore = AvatarStore();

  String _userName = '';
  String? _avatarPath;
  Uint8List? _avatarBytes;
  ThemeMode _themeMode = ThemeMode.dark;
  bool _isArabic = true;
  bool _loaded = false;

  String get userName => _userName;
  String? get avatarPath => _avatarPath;
  Uint8List? get avatarBytes => _avatarBytes;
  ThemeMode get themeMode => _themeMode;
  bool get isArabic => _isArabic;
  bool get isLoaded => _loaded;
  bool get hasUserName => _userName.trim().isNotEmpty;
  Locale get locale => Locale(_isArabic ? 'ar' : 'en');
  AppStrings get strings => AppStrings(_isArabic);
  bool get isDark => _themeMode == ThemeMode.dark;

  Future<void> load() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final storedName = preferences.getString(_nameKey)?.trim();
      final storedAvatar = preferences.getString(_avatarKey);
      final String? nextAvatar = await _avatarStore.resolveStoredAvatar(
        storedAvatar,
      );
      final Uint8List? nextAvatarBytes = nextAvatar == null
          ? null
          : await _avatarStore.readAvatarBytes(nextAvatar);
      final nextTheme = preferences.getString(_themeKey) == 'light'
          ? ThemeMode.light
          : ThemeMode.dark;
      final nextArabic = preferences.getString(_languageKey) != 'en';

      // Commit only after every read succeeded, so a partial failure keeps the
      // defaults rather than leaving a half-loaded state.
      if (storedName != null && storedName.isNotEmpty) {
        _userName = storedName;
      }
      _avatarPath = nextAvatar;
      _avatarBytes = nextAvatarBytes;
      _themeMode = nextTheme;
      _isArabic = nextArabic;
    } catch (_) {
      // Defaults keep the app usable if preferences are unavailable.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<bool> setUserName(String value) async {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    if (trimmed == _userName) return true;
    if (!await _write(_nameKey, trimmed)) return false;
    _userName = trimmed;
    notifyListeners();
    return true;
  }

  Future<bool> setAvatarPath(String? path) async {
    final normalized = (path == null || path.isEmpty) ? null : path;
    if (normalized == _avatarPath) return true;
    final persisted = normalized == null
        ? await _delete(_avatarKey)
        : await _write(_avatarKey, normalized);
    if (!persisted) return false;
    _avatarPath = normalized;
    notifyListeners();
    return true;
  }

  Future<String?> persistAvatar(AppFile source) async {
    final path = await _avatarStore.persistAvatar(source);
    if (path == null) return null;
    if (!await setAvatarPath(path)) return null;
    _avatarBytes = await _avatarStore.readAvatarBytes(path);
    notifyListeners();
    return path;
  }

  Future<bool> removeAvatar() async {
    final removed = await setAvatarPath(null);
    if (removed) {
      _avatarBytes = null;
      notifyListeners();
    }
    return removed;
  }

  Future<bool> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return true;
    final persisted = await _write(
      _themeKey,
      mode == ThemeMode.light ? 'light' : 'dark',
    );
    if (!persisted) return false;
    _themeMode = mode;
    notifyListeners();
    return true;
  }

  Future<bool> setArabic(bool value) async {
    if (_isArabic == value) return true;
    if (!await _write(_languageKey, value ? 'ar' : 'en')) return false;
    _isArabic = value;
    notifyListeners();
    return true;
  }

  Future<bool> _write(String key, String value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(key, value);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _delete(String key) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(key);
      return true;
    } catch (_) {
      return false;
    }
  }
}

class AppSettingsScope extends InheritedNotifier<AppSettingsController> {
  const AppSettingsScope({
    super.key,
    required AppSettingsController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppSettingsController of(BuildContext context) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<AppSettingsScope>();
    assert(scope != null, 'AppSettingsScope is missing above this context.');
    return scope!.notifier!;
  }
}
