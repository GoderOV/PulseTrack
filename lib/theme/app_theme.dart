import 'package:flutter/material.dart';

enum AppAccent {
  white('Монохром (Белый)', Color(0xFFFFFFFF)),
  lime('Неоновый лайм', Color(0xFFC6F432)),
  mint('Мятный', Color(0xFF8EB69B)),
  cobalt('Кобальт', Color(0xFF4F86F7));

  final String label;
  final Color color;
  const AppAccent(this.label, this.color);

  static AppAccent fromName(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return AppAccent.white;
  }
}

class AppColors {
  // Pure Monochrome palette (Dropset / Lift AI / @apexhabitapp)
  static const Color bgDeep = Color(0xFF0A0A0A);
  static const Color bgDeepIndigo = Color(0xFF101012);
  static const Color bgSurface = Color(0xFF161618);
  static const Color bgCard = Color(0xFF1C1C1F);
  static const Color bgElevated = Color(0xFF232327);
  static const Color borderMuted = Color(0xFF2D2D32);

  static const Color accentMint = Color(0xFFA1A1AA);
  static const Color accentPeach = Color(0xFFFFFFFF);
  static const Color accentCrimson = Color(0xFFEF4444);
  static const Color accentEmerald = Color(0xFF27272A);

  static const Color textPrimary = Color(0xFFFAFAFA);
  static const Color textSecondary = Color(0xFFA1A1AA);

  static Color dynamicAccent = const Color(0xFFFFFFFF);

  static const Color accentBlue = Color(0xFFFFFFFF);
  static const Color accentGreen = Color(0xFF22C55E);
  static const Color sleepEmpty = Color(0xFF1E1E22);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgDeep, Color(0xFF0E0E10), bgDeep],
  );

  static BoxDecoration glassCard({bool highlight = false}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      color: highlight ? bgCard.withOpacity(0.95) : bgSurface.withOpacity(0.92),
      border: Border.all(
        color: highlight ? dynamicAccent.withOpacity(0.32) : borderMuted.withOpacity(0.75),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.35),
          blurRadius: 16,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }
}

class AppTheme {
  static ThemeData buildTheme(Color accent) {
    AppColors.dynamicAccent = accent;
    final onAccent = accent.computeLuminance() > 0.5 ? const Color(0xFF0A0A0A) : Colors.white;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bgDeep,
      colorScheme: ColorScheme.dark(
        surface: AppColors.bgSurface,
        primary: accent,
        secondary: AppColors.accentMint,
        onPrimary: onAccent,
        onSurface: AppColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.borderMuted),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: onAccent,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: const BorderSide(color: AppColors.borderMuted),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgDeep,
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.7), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderMuted),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 20),
        titleMedium: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: TextStyle(color: AppColors.textPrimary, fontSize: 13.5),
        bodySmall: TextStyle(color: AppColors.textSecondary, fontSize: 12),
      ),
    );
  }
}
