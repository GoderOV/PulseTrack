import 'package:flutter/material.dart';

enum AppAccent {
  peach('Персиковый', Color(0xFFFFA586)),
  mint('Мятный', Color(0xFF8EB69B)),
  lime('Неоновый лайм', Color(0xFFA3E635)),
  cobalt('Кобальт', Color(0xFF4F86F7));

  final String label;
  final Color color;
  const AppAccent(this.label, this.color);

  static AppAccent fromName(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return AppAccent.peach;
  }
}

class AppColors {
  static const Color bgDeep = Color(0xFF051F20);
  static const Color bgDeepIndigo = Color(0xFF161E2F);
  static const Color bgSurface = Color(0xFF0B2B26);
  static const Color bgCard = Color(0xFF163832);
  static const Color bgElevated = Color(0xFF242F49);
  static const Color borderMuted = Color(0xFF384358);

  static const Color accentMint = Color(0xFF8EB69B);
  static const Color accentPeach = Color(0xFFFFA586);
  static const Color accentCrimson = Color(0xFFB51A2B);
  static const Color accentEmerald = Color(0xFF235347);

  static const Color textPrimary = Color(0xFFDAF1DE);
  static const Color textSecondary = Color(0xFF8EB69B);

  // Dynamic primary accent updated via AppTheme.setAccent
  static Color dynamicAccent = accentPeach;

  static const Color accentBlue = accentPeach;
  static const Color accentGreen = Color(0xFF34D399);
  static const Color sleepEmpty = Color(0xFF102A28);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [bgDeep, Color(0xFF0B2528), bgDeepIndigo],
  );

  static BoxDecoration glassCard({bool highlight = false}) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: highlight
            ? [bgElevated.withOpacity(0.82), bgCard.withOpacity(0.74)]
            : [bgSurface.withOpacity(0.76), bgDeepIndigo.withOpacity(0.62)],
      ),
      border: Border.all(
        color: highlight ? dynamicAccent.withOpacity(0.45) : borderMuted.withOpacity(0.42),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.24),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    );
  }
}

class AppTheme {
  static ThemeData buildTheme(Color accent) {
    AppColors.dynamicAccent = accent;
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: Colors.transparent,
      colorScheme: ColorScheme.dark(
        surface: AppColors.bgSurface,
        primary: accent,
        secondary: AppColors.accentMint,
        onSurface: AppColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgSurface.withOpacity(0.72),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: AppColors.borderMuted.withOpacity(0.42)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: const Color(0xFF161E2F),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.borderMuted.withOpacity(0.65)),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgDeep.withOpacity(0.65),
        labelStyle: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.75), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.borderMuted),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.borderMuted.withOpacity(0.55)),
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
