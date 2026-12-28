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

class AppColors {
  static bool isDark = false;

  // Semantic accents from @10019.8 Planner Reel
  static const Color coral = Color(0xFFE03E2D);
  static const Color olive = Color(0xFF7EB03C);
  static const Color skyBlue = Color(0xFF7DA2C8);
  static const Color indigo = Color(0xFF5B8DEF);
  static const Color violet = Color(0xFF8B6CE8);
  static const Color amber = Color(0xFFE89B3C);

  // Compile-time const palette (compatible with all existing const widgets)
  static const Color bgDeep = Color(0xFF121212);
  static const Color bgDeepIndigo = Color(0xFF141414);
  static const Color bgSurface = Color(0xFF1C1C1E);
  static const Color bgCard = Color(0xFF1F1F21);
  static const Color bgElevated = Color(0xFF28282A);
  static const Color borderMuted = Color(0xFF2C2C2E);

  static const Color textPrimary = Color(0xFFF5F5F5);
  static const Color textSecondary = Color(0xFFA1A1AA);

  static Color dynamicAccent = coral;

  static const Color accentBlue = coral;
  static const Color accentGreen = olive;
  static const Color accentPeach = coral;
  static const Color accentMint = olive;
  static const Color accentCrimson = coral;
  static const Color accentEmerald = olive;
  static const Color sleepEmpty = Color(0xFF28282A);

  static Color get pillActiveBg => isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413);
  static Color get pillActiveFg => isDark ? const Color(0xFF141413) : const Color(0xFFFFFFFF);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF121212), Color(0xFF141414)],
  );

  static BoxDecoration glassCard({bool highlight = false}) {
    final surface = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    final border = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE6E6E3);
    return BoxDecoration(
      borderRadius: BorderRadius.circular(16),
      color: surface,
      border: Border.all(
        color: highlight ? (isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413)).withOpacity(0.28) : border,
        width: 1,
      ),
    );
  }
}

class AppTheme {
  static ThemeData buildTheme({required bool isDark, required Color accent}) {
    AppColors.isDark = isDark;
    AppColors.dynamicAccent = accent;

    final bg = isDark ? const Color(0xFF121212) : const Color(0xFFF5F5F4);
    final surface = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF);
    final elevated = isDark ? const Color(0xFF28282A) : const Color(0xFFEFEFED);
    final border = isDark ? const Color(0xFF2C2C2E) : const Color(0xFFE6E6E3);
    final primary = isDark ? const Color(0xFFF5F5F5) : const Color(0xFF141413);
    final onPrimary = isDark ? const Color(0xFF141413) : const Color(0xFFFFFFFF);
    final secondaryText = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF787875);

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: primary,
        onPrimary: onPrimary,
        secondary: accent,
        onSecondary: Colors.white,
        error: AppColors.coral,
        onError: Colors.white,
        surface: surface,
        onSurface: primary,
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border, width: 1),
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
          foregroundColor: primary,
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: elevated,
        labelStyle: TextStyle(color: secondaryText, fontSize: 13),
        hintStyle: TextStyle(color: secondaryText.withOpacity(0.8), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: primary, fontWeight: FontWeight.w600, fontSize: 24, letterSpacing: -0.5),
        titleMedium: TextStyle(color: primary, fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: TextStyle(color: primary, fontSize: 13.5),
        bodySmall: TextStyle(color: secondaryText, fontSize: 12),
      ),
    );
  }
}
