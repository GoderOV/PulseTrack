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

/// Theme-aware palette matching @10019.8 Planner Reel 1:1.
class PlannerColors {
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color border;
  final Color ink;
  final Color muted;
  final Color pillBg;
  final Color pillFg;
  final Color emptyTile;

  static const Color coral = Color(0xFFE03E2D);
  static const Color olive = Color(0xFF7EB03C);
  static const Color sky = Color(0xFF7DA2C8);
  static const Color indigo = Color(0xFF5B8DEF);
  static const Color violet = Color(0xFF8B6CE8);
  static const Color amber = Color(0xFFE89B3C);

  const PlannerColors._({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.border,
    required this.ink,
    required this.muted,
    required this.pillBg,
    required this.pillFg,
    required this.emptyTile,
  });

  static const PlannerColors light = PlannerColors._(
    isDark: false,
    bg: Color(0xFFF5F5F4),
    surface: Color(0xFFFFFFFF),
    surfaceAlt: Color(0xFFEFEFED),
    border: Color(0xFFE6E6E3),
    ink: Color(0xFF141413),
    muted: Color(0xFF787875),
    pillBg: Color(0xFF141413),
    pillFg: Color(0xFFFFFFFF),
    emptyTile: Color(0xFFEBEBE8),
  );

  static const PlannerColors dark = PlannerColors._(
    isDark: true,
    bg: Color(0xFF121212),
    surface: Color(0xFF1C1C1E),
    surfaceAlt: Color(0xFF28282A),
    border: Color(0xFF2C2C2E),
    ink: Color(0xFFF5F5F5),
    muted: Color(0xFFA1A1AA),
    pillBg: Color(0xFFF5F5F5),
    pillFg: Color(0xFF141413),
    emptyTile: Color(0xFF28282A),
  );

  static PlannerColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  BoxDecoration card({bool inverted = false, bool highlight = false, double radius = 16}) {
    return BoxDecoration(
      color: inverted ? pillBg : surface,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: inverted ? pillBg : (highlight ? ink.withOpacity(0.45) : border),
        width: highlight ? 1.4 : 1,
      ),
    );
  }
}

/// Kept as compile-time constants so legacy screens keep compiling cleanly.
class AppColors {
  static bool isDark = false;
  static Color dynamicAccent = PlannerColors.coral;

  static const Color coral = PlannerColors.coral;
  static const Color olive = PlannerColors.olive;
  static const Color skyBlue = PlannerColors.sky;
  static const Color indigo = PlannerColors.indigo;
  static const Color violet = PlannerColors.violet;
  static const Color amber = PlannerColors.amber;

  static const Color bgDeep = Color(0xFF121212);
  static const Color bgDeepIndigo = Color(0xFF141414);
  static const Color bgSurface = Color(0xFF1C1C1E);
  static const Color bgCard = Color(0xFF1F1F21);
  static const Color bgElevated = Color(0xFF28282A);
  static const Color borderMuted = Color(0xFF2C2C2E);
  static const Color textPrimary = Color(0xFFF5F5F5);
  static const Color textSecondary = Color(0xFFA1A1AA);
  static const Color accentBlue = coral;
  static const Color accentGreen = olive;
  static const Color accentPeach = coral;
  static const Color accentMint = olive;
  static const Color accentCrimson = coral;
  static const Color accentEmerald = olive;
  static const Color sleepEmpty = Color(0xFF28282A);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF121212), Color(0xFF141414)],
  );

  static BoxDecoration glassCard({bool highlight = false}) {
    final c = isDark ? PlannerColors.dark : PlannerColors.light;
    return c.card(highlight: highlight);
  }
}

class AppTheme {
  static ThemeData buildTheme({required bool isDark, required Color accent}) {
    AppColors.isDark = isDark;
    AppColors.dynamicAccent = accent;
    final c = isDark ? PlannerColors.dark : PlannerColors.light;

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: c.pillBg,
        onPrimary: c.pillFg,
        secondary: accent,
        onSecondary: Colors.white,
        error: PlannerColors.coral,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.ink,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.pillBg,
          foregroundColor: c.pillFg,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          side: BorderSide(color: c.border),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surfaceAlt,
        labelStyle: TextStyle(color: c.muted, fontSize: 13),
        hintStyle: TextStyle(color: c.muted.withOpacity(0.8), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c.ink, width: 1.4),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: c.ink, fontWeight: FontWeight.w600, fontSize: 24, letterSpacing: -0.5),
        titleMedium: TextStyle(color: c.ink, fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: TextStyle(color: c.ink, fontSize: 13.5),
        bodySmall: TextStyle(color: c.muted, fontSize: 12),
      ),
    );
  }
}
