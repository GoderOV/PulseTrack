import 'package:flutter/material.dart';

enum AppAccent {
  coral('Коралл', Color(0xFFE03E2D)),
  olive('Олива', Color(0xFF7EB03C)),
  mono('Монохром', Color(0xFF141413)),
  sky('Небо', Color(0xFF7DA2C8));

  final String label;
  final Color color;
  const AppAccent(this.label, this.color);

  static AppAccent fromName(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return AppAccent.coral;
  }
}

/// Design system faithfully matching the @10019.8 Planner Reel:
/// Light alabaster (#F5F5F4 / #FFFFFF) and Dark matte charcoal (#121212 / #1C1C1E)
/// with Coral (#E03E2D), Olive Green (#7EB03C), and Soft Sky Blue (#7DA2C8).
class AppColors {
  static bool isDark = true;

  // Semantic accents (shared across Light & Dark themes)
  static const Color coral = Color(0xFFE03E2D);
  static const Color olive = Color(0xFF7EB03C);
  static const Color skyBlue = Color(0xFF7DA2C8);
  static const Color indigo = Color(0xFF5B8DEF);
  static const Color violet = Color(0xFF8B6CE8);
  static const Color amber = Color(0xFFE89B3C);

  // Dynamic theme-aware colors
  static Color get bgDeep => isDark ? const Color(0xFF121212) : const Color(0xFFF5F5F4);
  static Color get bgDeepIndigo => isDark ? const Color(0xFF141414) : const Color(0xFFF7F7F5);
  static Color get bgSurface => isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
  static Color get bgCard => isDark ? const Color(0xFF1F1F21) : const Color(0xFFFCFCFB);
  static Color get bgElevated => isDark ? const Color(0xFF28282A) : const Color(0xFFEFEFED);
  static Color get borderMuted => isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE6E6E3);

  static Color get textPrimary => isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413);
  static Color get textSecondary => isDark ? const Color(0xFFA1A1AA) : const Color(0xFF787875);

  static Color get pillActiveBg => isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413);
  static Color get pillActiveFg => isDark ? const Color(0xFF141413) : const Color(0xFFFFFFFF);

  static Color dynamicAccent = coral;

  // Compatibility aliases
  static Color get accentBlue => dynamicAccent;
  static const Color accentGreen = olive;
  static const Color accentPeach = coral;
  static const Color accentMint = olive;
  static const Color accentCrimson = coral;
  static const Color accentEmerald = olive;
  static Color get sleepEmpty => isDark ? const Color(0xFF28282A) : const Color(0xFFEFEFED);

  static LinearGradient get backgroundGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [bgDeep, bgDeepIndigo],
      );

  static BoxDecoration glassCard({bool highlight = false}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: bgSurface,
      border: Border.all(
        color: highlight ? textPrimary.withOpacity(0.28) : borderMuted,
        width: 1,
      ),
    );
  }
}

class AppTheme {
  static ThemeData buildTheme({required bool isDark, required Color accent}) {
    AppColors.isDark = isDark;
    AppColors.dynamicAccent = accent;

    final primary = isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413);
    final onPrimary = isDark ? const Color(0xFF141413) : const Color(0xFFFFFFFF);

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: AppColors.bgDeep,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: primary,
        onPrimary: onPrimary,
        secondary: accent,
        onSecondary: Colors.white,
        error: AppColors.coral,
        onError: Colors.white,
        surface: AppColors.bgSurface,
        onSurface: AppColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.borderMuted, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: onPrimary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.borderMuted),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgElevated,
        labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.8), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: AppColors.borderMuted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 24, letterSpacing: -0.5),
        titleMedium: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
        bodySmall: TextStyle(color: AppColors.textSecondary, fontSize: 12),
      ),
    );
  }
}
