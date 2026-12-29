import 'package:flutter/material.dart';

/// Cohesive Talmo-inspired design tokens for BOTH Light and Dark themes.
/// Every screen in v2.0.0 uses `PlannerColors.of(context)` — zero hardcoded dark cards on light bg!
class PlannerColors {
  final bool isDark;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color raised;
  final Color row;
  final Color well;
  final Color border;
  final Color borderStrong;
  final Color ink;
  final Color ink2;
  final Color muted;
  final Color inkCard;
  final Color inkCardText;
  final Color inkCardMuted;
  final Color inkCardTrack;
  final Color inkCardFill;
  final Color pillBg;
  final Color pillFg;
  final Color good;
  final Color goodSoft;
  final Color bad;
  final Color badSoft;
  final Color warn;
  final Color mark;
  final Color emptyTile;
  final Color accentBlue;

  static const Color coral = Color(0xFFA8322B);
  static const Color olive = Color(0xFF2E6B46);
  static const Color sky = Color(0xFF3D5A80);
  static const Color indigo = Color(0xFF575655);
  static const Color violet = Color(0xFF646464);
  static const Color amber = Color(0xFF8A5A00);

  const PlannerColors._({
    required this.isDark,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.raised,
    required this.row,
    required this.well,
    required this.border,
    required this.borderStrong,
    required this.ink,
    required this.ink2,
    required this.muted,
    required this.inkCard,
    required this.inkCardText,
    required this.inkCardMuted,
    required this.inkCardTrack,
    required this.inkCardFill,
    required this.pillBg,
    required this.pillFg,
    required this.good,
    required this.goodSoft,
    required this.bad,
    required this.badSoft,
    required this.warn,
    required this.mark,
    required this.emptyTile,
    required this.accentBlue,
  });

  static const PlannerColors light = PlannerColors._(
    isDark: false,
    bg: Color(0xFFE5E5E2),
    surface: Color(0xFFF5F5F3),
    surfaceAlt: Color(0xFFEDEDEA),
    raised: Color(0xFFFCFCFA),
    row: Color(0xFFEBEAE6),
    well: Color(0xFFDAD8D4),
    border: Color(0x14080808),
    borderStrong: Color(0x28080808),
    ink: Color(0xFF0A0A0A),
    ink2: Color(0xFF242424),
    muted: Color(0xFF5D5C5A),
    inkCard: Color(0xFF0B0B0C),
    inkCardText: Color(0xFFF2F2F0),
    inkCardMuted: Color(0xFFA8A8A5),
    inkCardTrack: Color(0xFF343438),
    inkCardFill: Color(0xFFF4F4F2),
    pillBg: Color(0xFF0A0A0A),
    pillFg: Color(0xFFF6F6F4),
    good: Color(0xFF247A48),
    goodSoft: Color(0x1F247A48),
    bad: Color(0xFFB3322B),
    badSoft: Color(0x1AB3322B),
    warn: Color(0xFF9A6500),
    mark: Color(0xFFD8D6D1),
    emptyTile: Color(0xFFDCDAD6),
    accentBlue: Color(0xFF355C8A),
  );

  static const PlannerColors dark = PlannerColors._(
    isDark: true,
    bg: Color(0xFF0C0C0D),
    surface: Color(0xFF161618),
    surfaceAlt: Color(0xFF1E1E21),
    raised: Color(0xFF252529),
    row: Color(0xFF1C1C1F),
    well: Color(0xFF2B2B30),
    border: Color(0x17FFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    ink: Color(0xFFEAEAE8),
    ink2: Color(0xFFCFCFCC),
    muted: Color(0xFF9E9EA0),
    inkCard: Color(0xFF060607),
    inkCardText: Color(0xFFF0F0EE),
    inkCardMuted: Color(0xFF9E9EA0),
    inkCardTrack: Color(0xFF2C2C31),
    inkCardFill: Color(0xFFEAEAE8),
    pillBg: Color(0xFFEAEAE8),
    pillFg: Color(0xFF0C0C0D),
    good: Color(0xFF5DC486),
    goodSoft: Color(0x245DC486),
    bad: Color(0xFFF08A80),
    badSoft: Color(0x24F08A80),
    warn: Color(0xFFE5B85B),
    mark: Color(0xFF3A3A3F),
    emptyTile: Color(0xFF26262B),
    accentBlue: Color(0xFF7CA7D9),
  );

  static PlannerColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  List<BoxShadow> get shadow => isDark
      ? [
          const BoxShadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 1)),
          const BoxShadow(color: Color(0x99000000), blurRadius: 24, spreadRadius: -14, offset: Offset(0, 12)),
        ]
      : [
          const BoxShadow(color: Color(0x0D080808), blurRadius: 2, offset: Offset(0, 1)),
          const BoxShadow(color: Color(0x24080808), blurRadius: 24, spreadRadius: -16, offset: Offset(0, 12)),
        ];

  BoxDecoration card({bool inverted = false, bool highlight = false, double radius = 24}) {
    return BoxDecoration(
      color: inverted
          ? inkCard.withValues(alpha: 0.92)
          : (isDark ? const Color(0xB8181A20) : const Color(0xCCFFFFFF)),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: inverted
            ? const Color(0x30FFFFFF)
            : (highlight ? good.withValues(alpha: 0.55) : (isDark ? const Color(0x28FFFFFF) : const Color(0x99FFFFFF))),
        width: 1.1,
      ),
      boxShadow: shadow,
    );
  }
}

class AppTheme {
  static ThemeData buildTheme({required bool isDark}) {
    final c = isDark ? PlannerColors.dark : PlannerColors.light;

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: c.bg,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: c.pillBg,
        onPrimary: c.pillFg,
        secondary: c.good,
        onSecondary: Colors.white,
        error: c.bad,
        onError: Colors.white,
        surface: c.surface,
        onSurface: c.ink,
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: c.border, width: 1),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.inkCard,
        contentTextStyle: TextStyle(color: c.inkCardText, fontSize: 13),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerTheme: DividerThemeData(color: c.border, space: 1),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: c.pillBg,
          foregroundColor: c.pillFg,
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          backgroundColor: c.raised,
          side: BorderSide(color: c.borderStrong),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return c.pillBg;
            return c.raised;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return c.pillFg;
            return c.ink;
          }),
          side: WidgetStateProperty.all(BorderSide(color: c.border)),
          shape: WidgetStateProperty.all(RoundedRectangleBorder(borderRadius: BorderRadius.circular(99))),
          textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.raised,
        labelStyle: TextStyle(color: c.muted, fontSize: 12.5),
        hintStyle: TextStyle(color: c.muted.withOpacity(0.75), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.ink, width: 1.4),
        ),
      ),
      textTheme: TextTheme(
        headlineSmall: TextStyle(color: c.ink, fontWeight: FontWeight.w600, fontSize: 28, letterSpacing: -0.7),
        titleMedium: TextStyle(color: c.ink, fontWeight: FontWeight.w600, fontSize: 15),
        bodyMedium: TextStyle(color: c.ink, fontSize: 13.5, fontWeight: FontWeight.w500),
        bodySmall: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w500),
      ),
    );
  }
}
