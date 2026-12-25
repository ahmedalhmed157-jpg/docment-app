import 'package:flutter/material.dart';

/// The application's colour palette. It is attached to [ThemeData] as a
/// [ThemeExtension] so the light and dark themes can share the same widgets.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color primary;
  final Color secondary;
  final Color success;
  final Color warning;
  final Color danger;
  final Color textPrimary;
  final Color textSecondary;
  final Color border;

  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.primary,
    required this.secondary,
    required this.success,
    required this.warning,
    required this.danger,
    required this.textPrimary,
    required this.textSecondary,
    required this.border,
  });

  // Deep navy surfaces with calm cyan and violet accents.
  static const AppColors dark = AppColors(
    background: Color(0xFF0B1220),
    surface: Color(0xFF111C2E),
    surfaceElevated: Color(0xFF17263B),
    primary: Color(0xFF55C4F2),
    secondary: Color(0xFF9A8AF2),
    success: Color(0xFF52C99A),
    warning: Color(0xFFF2B968),
    danger: Color(0xFFF0788B),
    textPrimary: Color(0xFFF2F6FC),
    textSecondary: Color(0xFFA8B5C9),
    border: Color(0xFF2A3B53),
  );

  // Soft blue-grey canvas and clean white cards for the light theme.
  static const AppColors light = AppColors(
    background: Color(0xFFEEF3FA),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF8FAFE),
    primary: Color(0xFF1476AD),
    secondary: Color(0xFF735CC8),
    success: Color(0xFF238D68),
    warning: Color(0xFFB97924),
    danger: Color(0xFFD65B70),
    textPrimary: Color(0xFF1A2A42),
    textSecondary: Color(0xFF66758D),
    border: Color(0xFFDCE5F0),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? primary,
    Color? secondary,
    Color? success,
    Color? warning,
    Color? danger,
    Color? textPrimary,
    Color? textSecondary,
    Color? border,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      border: border ?? this.border,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      border: Color.lerp(border, other.border, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.dark;
}

class AppTheme {
  AppTheme._();

  /// Arabic-first typeface. IBM Plex Sans Arabic pairs a modern geometric
  /// Latin design with a calm, highly legible Arabic Naskh.
  static const String appFontFamily = 'IBMPlexSansArabic';

  // Kept as constants for places that need a colour before a context exists.
  static const Color primary = Color(0xFF55C4F2);
  static const Color background = Color(0xFF0B1220);

  static ThemeData get darkTheme => _build(Brightness.dark, AppColors.dark);
  static ThemeData get lightTheme => _build(Brightness.light, AppColors.light);

  static ThemeData _build(Brightness brightness, AppColors colors) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: colors.primary,
      brightness: brightness,
      surface: colors.surface,
    );
    final onPrimary = isDark ? const Color(0xFF082236) : Colors.white;

    final baseTextTheme =
        Typography.material2021(
          platform: TargetPlatform.android,
          colorScheme: scheme,
        ).black.apply(
          bodyColor: colors.textPrimary,
          displayColor: colors.textPrimary,
          fontFamily: appFontFamily,
        );

    final rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: appFontFamily,
      scaffoldBackgroundColor: colors.background,
      colorScheme: scheme.copyWith(
        primary: colors.primary,
        onPrimary: onPrimary,
        secondary: colors.secondary,
        onSecondary: isDark ? const Color(0xFF151B32) : Colors.white,
        secondaryContainer: isDark
            ? const Color(0xFF302B52)
            : const Color(0xFFECE8FC),
        onSecondaryContainer: isDark
            ? const Color(0xFFE6E1FF)
            : const Color(0xFF463A78),
        primaryContainer: isDark
            ? const Color(0xFF18384B)
            : const Color(0xFFDCEFF9),
        onPrimaryContainer: isDark
            ? const Color(0xFFD7F3FF)
            : const Color(0xFF0B4263),
        surface: colors.surface,
        onSurfaceVariant: colors.textSecondary,
        surfaceTint: Colors.transparent,
        onSurface: colors.textPrimary,
        error: colors.danger,
        onError: Colors.white,
        outline: colors.border,
        outlineVariant: colors.border,
        surfaceContainerHighest: colors.surfaceElevated,
      ),
      extensions: <ThemeExtension<dynamic>>[colors],
      textTheme: baseTextTheme.copyWith(
        headlineSmall: baseTextTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: -0.2,
        ),
        titleLarge: baseTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w900,
          letterSpacing: -0.1,
        ),
        titleMedium: baseTextTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w800,
        ),
        bodyMedium: baseTextTheme.bodyMedium?.copyWith(height: 1.5),
        bodySmall: baseTextTheme.bodySmall?.copyWith(height: 1.45),
        labelLarge: baseTextTheme.labelLarge?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          color: colors.textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w800,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceElevated,
        elevation: 0,
        margin: const EdgeInsets.all(8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: colors.border, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 50),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: rounded,
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: onPrimary,
          minimumSize: const Size(0, 50),
          elevation: 0,
          shadowColor: Colors.transparent,
          shape: rounded,
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.textPrimary,
          backgroundColor: colors.surfaceElevated,
          side: BorderSide(color: colors.border, width: 1),
          minimumSize: const Size(0, 48),
          shape: rounded,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: colors.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        hintStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
        labelStyle: TextStyle(color: colors.textSecondary, fontSize: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.border, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: colors.primary, width: 1.8),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: colors.surfaceElevated,
        contentTextStyle: TextStyle(color: colors.textPrimary),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: DividerThemeData(color: colors.border, thickness: 1),
      chipTheme: ChipThemeData(
        backgroundColor: colors.surfaceElevated,
        side: BorderSide(color: colors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        labelStyle: TextStyle(
          color: colors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: colors.primary),
    );
  }
}
