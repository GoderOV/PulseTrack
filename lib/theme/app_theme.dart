import 'package:flutter/material.dart';

enum AppAccent {
  mono('Монохром (Talmo)', Color(0xFF0A0A0A)),
  good('Зелёный', Color(0xFF2E6B46)),
  info('Сланец', Color(0xFF3D5A80)),
  coral('Коралл', Color(0xFFA8322B));

  final String label;
  final Color color;
  const AppAccent(this.label, this.color);

  static AppAccent fromName(String? name) {
    for (final a in values) {
      if (a.name == name) return a;
    }
    return AppAccent.mono;
  }
}

/// Exact design tokens extracted from live Talmo demo (https://demo.codeandchill.store/talmo/).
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

  // Kept for semantic charts & legacy references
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
  });

  static const PlannerColors light = PlannerColors._(
    isDark: false,
    bg: Color(0xFFE5E5E2), // --stone-ground
    surface: Color(0xFFF2F2F2), // --paper
    surfaceAlt: Color(0xFFEDEDED), // --paper-2
    raised: Color(0xFFFAFAFA), // --white-1 (floating nav, buttons, inputs)
    row: Color(0xFFEBE9E9), // --paper-3
    well: Color(0xFFD8D6D4), // --stone-1
    border: Color(0x14080808), // --line
    borderStrong: Color(0x26080808), // --line-2
    ink: Color(0xFF0A0A0A), // --black-2
    ink2: Color(0xFF242424),
    muted: Color(0xFF575655), // --grey-text
    inkCard: Color(0xFF080808), // .card--ink / .kpi--ink
    inkCardText: Color(0xFFE0E0E0),
    inkCardMuted: Color(0xFFA4A4A4),
    inkCardTrack: Color(0xFF3B3B3B),
    inkCardFill: Color(0xFFF4F4F4),
    pillBg: Color(0xFF0A0A0A),
    pillFg: Color(0xFFF4F4F4),
    good: Color(0xFF2E6B46),
    goodSoft: Color(0x1F2E6B46),
    bad: Color(0xFFA8322B),
    badSoft: Color(0x1AA8322B),
    warn: Color(0xFF8A5A00),
    mark: Color(0xFFD8D6D4),
    emptyTile: Color(0xFFD8D6D4),
  );

  static const PlannerColors dark = PlannerColors._(
    isDark: true,
    bg: Color(0xFF0D0D0D),
    surface: Color(0xFF161616),
    surfaceAlt: Color(0xFF1C1C1C),
    raised: Color(0xFF262626),
    row: Color(0xFF1F1F1F),
    well: Color(0xFF2B2B2B),
    border: Color(0x14FFFFFF),
    borderStrong: Color(0x26FFFFFF),
    ink: Color(0xFFE0E0E0),
    ink2: Color(0xFFC9C9C9),
    muted: Color(0xFFA4A4A4),
    inkCard: Color(0xFF050505),
    inkCardText: Color(0xFFE0E0E0),
    inkCardMuted: Color(0xFFA4A4A4),
    inkCardTrack: Color(0xFF2B2B2B),
    inkCardFill: Color(0xFFE0E0E0),
    pillBg: Color(0xFFE0E0E0),
    pillFg: Color(0xFF0A0A0A),
    good: Color(0xFF7FC79B),
    goodSoft: Color(0x217FC79B),
    bad: Color(0xFFF08A80),
    badSoft: Color(0x21F08A80),
    warn: Color(0xFFE0B05C),
    mark: Color(0xFF575655),
    emptyTile: Color(0xFF2B2B2B),
  );

  static PlannerColors of(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  List<BoxShadow> get shadow => isDark
      ? [const BoxShadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 1)), const BoxShadow(color: Color(0xA6000000), blurRadius: 26, spreadRadius: -14, offset: Offset(0, 12))]
      : [const BoxShadow(color: Color(0x0A080808), blurRadius: 1, offset: Offset(0, 1)), const BoxShadow(color: Color(0x2E080808), blurRadius: 26, spreadRadius: -16, offset: Offset(0, 14))];

  BoxDecoration card({bool inverted = false, bool highlight = false, double radius = 24}) {
    return BoxDecoration(
      color: inverted ? inkCard.withOpacity(0.96) : surface.withOpacity(isDark ? 0.84 : 0.88),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: inverted
            ? const Color(0x24FFFFFF)
            : (highlight ? ink.withOpacity(0.35) : (isDark ? const Color(0x22FFFFFF) : const Color(0x18080808))),
        width: 1,
      ),
      boxShadow: shadow,
    );
  }
}

/// Compile-time constants kept for legacy screens compatibility.
class AppColors {
  static bool isDark = false;
  static Color dynamicAccent = const Color(0xFF0A0A0A);

  static const Color coral = Color(0xFFA8322B);
  static const Color olive = Color(0xFF2E6B46);
  static const Color skyBlue = Color(0xFF3D5A80);
  static const Color indigo = Color(0xFF575655);
  static const Color violet = Color(0xFF646464);
  static const Color amber = Color(0xFF8A5A00);

  static const Color bgDeep = Color(0xFF0D0D0D);
  static const Color bgDeepIndigo = Color(0xFF161616);
  static const Color bgSurface = Color(0xFF161616);
  static const Color bgCard = Color(0xFF1C1C1C);
  static const Color bgElevated = Color(0xFF262626);
  static const Color borderMuted = Color(0xFF2C2C2E);
  static const Color textPrimary = Color(0xFFE0E0E0);
  static const Color textSecondary = Color(0xFFA4A4A4);
  static const Color accentBlue = Color(0xFFE0E0E0);
  static const Color accentGreen = Color(0xFF7FC79B);
  static const Color accentPeach = Color(0xFFE0E0E0);
  static const Color accentMint = Color(0xFF7FC79B);
  static const Color accentCrimson = Color(0xFFF08A80);
  static const Color accentEmerald = Color(0xFF2E6B46);
  static const Color sleepEmpty = Color(0xFF2B2B2B);

  static const LinearGradient backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0D0D0D), Color(0xFF161616)],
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(99)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.raised,
        labelStyle: TextStyle(color: c.muted, fontSize: 13),
        hintStyle: TextStyle(color: c.muted.withOpacity(0.8), fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
