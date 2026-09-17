import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Color Palette ───────────────────────────────────────────────────────────
// Matiks-inspired dark theme: pure black canvas, dark-gray surfaces, a
// switchable accent. Fields are non-const `static Color` (not `static
// const`) so a theme switch can mutate them in place at runtime -- every
// widget in the app reads these directly (AppCard, StatCard, AppChip,
// ColorCard, etc.), so repainting these values is what re-themes the whole
// app. See ThemePalette / ThemeController below for how switching works.
abstract class AppColors {
  // Backgrounds -- identical across every accent theme by design (see the
  // planning discussion: "same black base, swap accent colors", not full
  // redesigns per theme). Only the accent-driven fields below actually
  // change when the theme switches.
  static Color bgPrimary    = const Color(0xFF000000);   // pure black canvas
  static Color bgSecondary  = const Color(0xFF000000);
  static Color bgElevated   = const Color(0xFF242E38);   // bluish-dark elevated surface
  static Color bgCard       = const Color(0xFF1E1E1E);   // dark gray card surface
  static Color surfaceSubtle = const Color(0xFF171717);

  // Accent cards (the signature colored task cards) -- re-tinted dark so the
  // accent stays sparing rather than a full-screen wash. Each keeps its
  // original semantic role (purple = mascot/in-progress, green = success,
  // yellow = warning, peach = danger) just recolored for black. cardGreen
  // tracks the active theme's accent; the other three stay fixed semantic
  // colors regardless of theme (warning is always amber, danger always red).
  static Color cardGreen    = const Color(0xFF10331F);   // muted success/accent surface
  static Color cardPurple   = const Color(0xFF2A2740);   // muted purple / mascot surface
  static const cardYellow   = Color(0xFF332B10);   // muted warning surface (fixed)
  static const cardPeach    = Color(0xFF33201A);   // muted danger surface (fixed)

  // Primary accent — the themeable color. Used for CTAs, active states, key
  // numbers and headline highlights. Kept out of large background washes;
  // it shows up as button fills/outlines, selected chips, progress, and
  // icon tints. This is what actually changes when you switch themes.
  static Color accentPrimary   = const Color(0xFF00FF66);
  static Color accentGlow      = const Color(0x1500FF66);
  static Color accentSecondary = const Color(0xFF8B8EF8);   // secondary/mascot accent

  // Semantic -- success tracks the theme accent (it always has, even before
  // theming existed: success == accentPrimary in the original palette).
  // warning/danger stay fixed regardless of theme, since they're meaningful
  // status colors, not brand colors.
  static Color success       = const Color(0xFF00FF66);
  static Color successSubtle = const Color(0xFF10331F);
  static const warning       = Color(0xFFF5B84A);
  static const warningSubtle = Color(0xFF332B10);
  static const danger        = Color(0xFFFF5C5C);
  static const dangerSubtle  = Color(0xFF33201A);

  // Text -- fixed across themes.
  static const textPrimary   = Color(0xFFFFFFFF);
  static const textSecondary = Color(0xFFA0AAB2);
  static const textTertiary  = Color(0xFF8A9BA8);

  // Borders -- fixed across themes.
  static const borderSubtle  = Color(0xFF232323);
  static const borderDefault = Color(0xFF33393E);
  static const borderMuted   = Color(0xFF454C52);

  // Heatmap — dark cell up through fully-saturated accent. Tracks the theme
  // so the heatmap's "hot" color always matches the active accent instead
  // of looking mismatched against a re-themed app.
  static Color heatmapEmpty  = const Color(0xFF1E1E1E);
  static Color heatmapLevel1 = const Color(0xFF0F3320);
  static Color heatmapLevel2 = const Color(0xFF117A3E);
  static Color heatmapLevel3 = const Color(0xFF0FB259);
  static Color heatmapLevel4 = const Color(0xFF00E070);
  static Color heatmapLevel5 = const Color(0xFF00FF66);
}

/// A themeable subset of AppColors -- deliberately small. Backgrounds, text,
/// borders, and semantic warning/danger colors stay fixed across every
/// theme by design (see the planning discussion: same black base, swap the
/// accent, not four different-looking apps). Only what's listed here
/// changes when the theme switches. accentSecondary is included here (it
/// wasn't in v1) so each theme can be a real two-color mix -- a primary
/// accent plus a distinct secondary/mascot tone -- rather than one color
/// re-tinted five ways.
class ThemePalette {
  final String id;
  final String label;
  final Color accentPrimary;
  final Color accentSecondary;
  final Color accentGlow;
  final Color cardGreen;
  final Color cardPurple;
  final Color success;
  final Color successSubtle;
  final List<Color> heatmapLevels; // 5 steps, empty->full accent

  const ThemePalette({
    required this.id,
    required this.label,
    required this.accentPrimary,
    required this.accentSecondary,
    required this.accentGlow,
    required this.cardGreen,
    required this.cardPurple,
    required this.success,
    required this.successSubtle,
    required this.heatmapLevels,
  });
}

/// v2: 14 themes instead of 4. Each is a real two-color mix (a primary
/// accent + a distinct secondary tone, not just one hue re-tinted), while
/// still sharing the same black background and fixed warning/danger
/// semantics every theme has had from the start. Accent hues stay bright
/// (similar luminance to the original neon green) since several buttons
/// hardcode black foreground text/icons on top of accentPrimary -- a dark,
/// low-luminance primary would make that text unreadable. Making
/// onPrimary itself themeable would lift this constraint but is real added
/// scope, not a quick add -- noted here again since it still applies to
/// every theme below.
abstract class AppThemes {
  static const matiksGreen = ThemePalette(
    id: 'matiks_green',
    label: 'Matiks Green',
    accentPrimary: Color(0xFF00FF66),
    accentSecondary: Color(0xFF8B8EF8),
    accentGlow: Color(0x1500FF66),
    cardGreen: Color(0xFF10331F),
    cardPurple: Color(0xFF2A2740),
    success: Color(0xFF00FF66),
    successSubtle: Color(0xFF10331F),
    heatmapLevels: [
      Color(0xFF0F3320), Color(0xFF117A3E), Color(0xFF0FB259),
      Color(0xFF00E070), Color(0xFF00FF66),
    ],
  );

  static const focusBlue = ThemePalette(
    id: 'focus_blue',
    label: 'Focus Blue',
    accentPrimary: Color(0xFF4DC3FF),
    accentSecondary: Color(0xFF8B8EF8),
    accentGlow: Color(0x154DC3FF),
    cardGreen: Color(0xFF122A3D),
    cardPurple: Color(0xFF2A2740),
    success: Color(0xFF4DC3FF),
    successSubtle: Color(0xFF122A3D),
    heatmapLevels: [
      Color(0xFF0F2333), Color(0xFF16497A), Color(0xFF1F72B0),
      Color(0xFF2E9EE0), Color(0xFF4DC3FF),
    ],
  );

  static const sunsetAmber = ThemePalette(
    id: 'sunset_amber',
    label: 'Sunset Amber',
    accentPrimary: Color(0xFFFFB13D),
    accentSecondary: Color(0xFFFF6F91),
    accentGlow: Color(0x15FFB13D),
    cardGreen: Color(0xFF332610),
    cardPurple: Color(0xFF33202A),
    success: Color(0xFFFFB13D),
    successSubtle: Color(0xFF332610),
    heatmapLevels: [
      Color(0xFF332411), Color(0xFF6B4A12), Color(0xFFA66C14),
      Color(0xFFD98E1A), Color(0xFFFFB13D),
    ],
  );

  static const crimsonDrive = ThemePalette(
    id: 'crimson_drive',
    label: 'Crimson Drive',
    accentPrimary: Color(0xFFFF3D81),
    accentSecondary: Color(0xFFFFB13D),
    accentGlow: Color(0x15FF3D81),
    cardGreen: Color(0xFF331621),
    cardPurple: Color(0xFF332310),
    success: Color(0xFFFF3D81),
    successSubtle: Color(0xFF331621),
    heatmapLevels: [
      Color(0xFF2A1019), Color(0xFF661433), Color(0xFF991A4D),
      Color(0xFFCC2258), Color(0xFFFF3D81),
    ],
  );

  static const violetDusk = ThemePalette(
    id: 'violet_dusk',
    label: 'Violet Dusk',
    accentPrimary: Color(0xFFB388FF),
    accentSecondary: Color(0xFF4DC3FF),
    accentGlow: Color(0x15B388FF),
    cardGreen: Color(0xFF261A40),
    cardPurple: Color(0xFF1A2740),
    success: Color(0xFFB388FF),
    successSubtle: Color(0xFF261A40),
    heatmapLevels: [
      Color(0xFF20163A), Color(0xFF432C73), Color(0xFF6941A6),
      Color(0xFF9364D9), Color(0xFFB388FF),
    ],
  );

  static const mintFrost = ThemePalette(
    id: 'mint_frost',
    label: 'Mint Frost',
    accentPrimary: Color(0xFF3DFFC0),
    accentSecondary: Color(0xFF4DC3FF),
    accentGlow: Color(0x153DFFC0),
    cardGreen: Color(0xFF0F332A),
    cardPurple: Color(0xFF122A3D),
    success: Color(0xFF3DFFC0),
    successSubtle: Color(0xFF0F332A),
    heatmapLevels: [
      Color(0xFF0D2620), Color(0xFF135C48), Color(0xFF1B8F6E),
      Color(0xFF28C598), Color(0xFF3DFFC0),
    ],
  );

  static const goldRush = ThemePalette(
    id: 'gold_rush',
    label: 'Gold Rush',
    accentPrimary: Color(0xFFFFD65A),
    accentSecondary: Color(0xFFFF6F91),
    accentGlow: Color(0x15FFD65A),
    cardGreen: Color(0xFF33301A),
    cardPurple: Color(0xFF33202A),
    success: Color(0xFFFFD65A),
    successSubtle: Color(0xFF33301A),
    heatmapLevels: [
      Color(0xFF302B14), Color(0xFF66591C), Color(0xFF998522),
      Color(0xFFCCB22A), Color(0xFFFFD65A),
    ],
  );

  static const coralReef = ThemePalette(
    id: 'coral_reef',
    label: 'Coral Reef',
    accentPrimary: Color(0xFFFF6F5A),
    accentSecondary: Color(0xFF3DFFC0),
    accentGlow: Color(0x15FF6F5A),
    cardGreen: Color(0xFF331F1A),
    cardPurple: Color(0xFF0F332A),
    success: Color(0xFFFF6F5A),
    successSubtle: Color(0xFF331F1A),
    heatmapLevels: [
      Color(0xFF2E1A15), Color(0xFF6B3A2E), Color(0xFFA65648),
      Color(0xFFD97C5E), Color(0xFFFF6F5A),
    ],
  );

  static const cyberLime = ThemePalette(
    id: 'cyber_lime',
    label: 'Cyber Lime',
    accentPrimary: Color(0xFFD4FF3D),
    accentSecondary: Color(0xFFB388FF),
    accentGlow: Color(0x15D4FF3D),
    cardGreen: Color(0xFF2B331A),
    cardPurple: Color(0xFF261A40),
    success: Color(0xFFD4FF3D),
    successSubtle: Color(0xFF2B331A),
    heatmapLevels: [
      Color(0xFF262C13), Color(0xFF525E1E), Color(0xFF7E8F28),
      Color(0xFFAAC132), Color(0xFFD4FF3D),
    ],
  );

  static const deepOcean = ThemePalette(
    id: 'deep_ocean',
    label: 'Deep Ocean',
    accentPrimary: Color(0xFF3DDBFF),
    accentSecondary: Color(0xFFFFD65A),
    accentGlow: Color(0x153DDBFF),
    cardGreen: Color(0xFF0F2A33),
    cardPurple: Color(0xFF33301A),
    success: Color(0xFF3DDBFF),
    successSubtle: Color(0xFF0F2A33),
    heatmapLevels: [
      Color(0xFF0D262C), Color(0xFF135A6B), Color(0xFF1B8AA3),
      Color(0xFF28BCDB), Color(0xFF3DDBFF),
    ],
  );

  static const roseGold = ThemePalette(
    id: 'rose_gold',
    label: 'Rose Gold',
    accentPrimary: Color(0xFFFFA5C0),
    accentSecondary: Color(0xFFFFD65A),
    accentGlow: Color(0x15FFA5C0),
    cardGreen: Color(0xFF33212A),
    cardPurple: Color(0xFF33301A),
    success: Color(0xFFFFA5C0),
    successSubtle: Color(0xFF33212A),
    heatmapLevels: [
      Color(0xFF302028), Color(0xFF66324F), Color(0xFF994577),
      Color(0xFFCC70A0), Color(0xFFFFA5C0),
    ],
  );

  static const electricIndigo = ThemePalette(
    id: 'electric_indigo',
    label: 'Electric Indigo',
    accentPrimary: Color(0xFF6F7CFF),
    accentSecondary: Color(0xFF3DFFC0),
    accentGlow: Color(0x156F7CFF),
    cardGreen: Color(0xFF1A1F40),
    cardPurple: Color(0xFF0F332A),
    success: Color(0xFF6F7CFF),
    successSubtle: Color(0xFF1A1F40),
    heatmapLevels: [
      Color(0xFF171B33), Color(0xFF2E3773), Color(0xFF4550A6),
      Color(0xFF5A66D9), Color(0xFF6F7CFF),
    ],
  );

  static const emeraldNight = ThemePalette(
    id: 'emerald_night',
    label: 'Emerald Night',
    accentPrimary: Color(0xFF2ED9A3),
    accentSecondary: Color(0xFFB388FF),
    accentGlow: Color(0x152ED9A3),
    cardGreen: Color(0xFF0F332A),
    cardPurple: Color(0xFF261A40),
    success: Color(0xFF2ED9A3),
    successSubtle: Color(0xFF0F332A),
    heatmapLevels: [
      Color(0xFF0D2620), Color(0xFF135048), Color(0xFF1B7D6E),
      Color(0xFF23A88E), Color(0xFF2ED9A3),
    ],
  );

  static const flamingoPop = ThemePalette(
    id: 'flamingo_pop',
    label: 'Flamingo Pop',
    accentPrimary: Color(0xFFFF4FA3),
    accentSecondary: Color(0xFF4DC3FF),
    accentGlow: Color(0x15FF4FA3),
    cardGreen: Color(0xFF33172A),
    cardPurple: Color(0xFF122A3D),
    success: Color(0xFFFF4FA3),
    successSubtle: Color(0xFF33172A),
    heatmapLevels: [
      Color(0xFF2E1424), Color(0xFF66204E), Color(0xFF992C76),
      Color(0xFFCC3D96), Color(0xFFFF4FA3),
    ],
  );

  static const all = [
    matiksGreen, focusBlue, sunsetAmber, crimsonDrive, violetDusk,
    mintFrost, goldRush, coralReef, cyberLime, deepOcean,
    roseGold, electricIndigo, emeraldNight, flamingoPop,
  ];

  static ThemePalette byId(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => matiksGreen);
}

/// Mutates the live AppColors fields to match a palette. This is the whole
/// mechanism theme-switching relies on: every screen already reads
/// AppColors.xxx directly, so once these fields are reassigned, the next
/// full rebuild (CatOSApp watches activeThemeIdProvider and keys ShellScreen
/// with it -- see main.dart) picks up the new values with no per-screen changes needed.
void applyThemePalette(ThemePalette palette) {
  AppColors.accentPrimary = palette.accentPrimary;
  AppColors.accentSecondary = palette.accentSecondary;
  AppColors.accentGlow = palette.accentGlow;
  AppColors.cardGreen = palette.cardGreen;
  AppColors.cardPurple = palette.cardPurple;
  AppColors.success = palette.success;
  AppColors.successSubtle = palette.successSubtle;
  AppColors.heatmapLevel1 = palette.heatmapLevels[0];
  AppColors.heatmapLevel2 = palette.heatmapLevels[1];
  AppColors.heatmapLevel3 = palette.heatmapLevels[2];
  AppColors.heatmapLevel4 = palette.heatmapLevels[3];
  AppColors.heatmapLevel5 = palette.heatmapLevels[4];
}


/// (see AppTheme.light() below). Nothing in the app reads from this directly
/// any more -- AppColors above is now the live dark palette.
abstract class AppColorsLight {
  static const bgPrimary    = Color(0xFFF7F7F5);
  static const bgSecondary  = Color(0xFFFFFFFF);
  static const bgCard       = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF0F0EC);
  static const cardGreen    = Color(0xFFCDE8B4);
  static const cardPurple   = Color(0xFFD4CAFF);
  static const cardYellow   = Color(0xFFF5EDBA);
  static const cardPeach    = Color(0xFFFFD9C8);
  static const accentPrimary   = Color(0xFF5D5FEF);
  static const accentSecondary = Color(0xFF8B8EF8);
  static const success       = Color(0xFF3DAB6B);
  static const warning       = Color(0xFFE9A23B);
  static const danger        = Color(0xFFE8463C);
  static const textPrimary   = Color(0xFF1A1A2E);
  static const textSecondary = Color(0xFF6B6B80);
  static const borderDefault = Color(0xFFDDDDDA);
}

// ─── Spacing System (4px grid) ───────────────────────────────────────────────

abstract class AppSpacing {
  static const double xs   = 4.0;
  static const double sm   = 8.0;
  static const double md   = 12.0;
  static const double base = 16.0;
  static const double lg   = 20.0;
  static const double xl   = 24.0;
  static const double xxl  = 32.0;
  static const double xxxl = 40.0;
  static const double huge = 48.0;
  static const double massive = 64.0;
}

// ─── Border Radius ────────────────────────────────────────────────────────────
// Matiks-style rounded-square corners, not fully circular pills for cards.

abstract class AppRadius {
  static const double xs   = 6.0;
  static const double sm   = 10.0;
  static const double md   = 14.0;
  static const double lg   = 18.0;
  static const double xl   = 22.0;
  static const double full = 999.0;
}

// ─── Typography ───────────────────────────────────────────────────────────────
// Bold, slightly condensed, punchy -- Space Grotesk carries the personality
// (headers, stats, buttons); JetBrains Mono stays for the timer digits and
// other tabular numbers, which suits the "big number" Matiks aesthetic well.

abstract class AppTextStyles {
  static TextStyle display(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 32, fontWeight: FontWeight.w700,
        height: 1.2, color: AppColors.textPrimary,
      );

  static TextStyle h1(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 24, fontWeight: FontWeight.w700,
        height: 1.3, color: AppColors.textPrimary,
      );

  static TextStyle h2(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 20, fontWeight: FontWeight.w700,
        height: 1.35, color: AppColors.textPrimary,
      );

  static TextStyle h3(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 16, fontWeight: FontWeight.w600,
        height: 1.4, color: AppColors.textPrimary,
      );

  static TextStyle body(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 14, fontWeight: FontWeight.w400,
        height: 1.6, color: AppColors.textPrimary,
      );

  static TextStyle caption(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 12, fontWeight: FontWeight.w400,
        height: 1.5, color: AppColors.textSecondary,
      );

  static TextStyle label(BuildContext context) => GoogleFonts.spaceGrotesk(
        fontSize: 11, fontWeight: FontWeight.w600,
        height: 1.4, color: AppColors.textSecondary,
        letterSpacing: 0.3,
      );

  static TextStyle mono(BuildContext context) => GoogleFonts.jetBrainsMono(
        fontSize: 14, fontWeight: FontWeight.w500,
        height: 1.4, color: AppColors.textPrimary,
      );
}

// ─── Duration & Curve Constants ───────────────────────────────────────────────

abstract class AppDurations {
  static const fast   = Duration(milliseconds: 150);
  static const medium = Duration(milliseconds: 300);
  static const slow   = Duration(milliseconds: 500);
  static const slower = Duration(milliseconds: 700);
}

abstract class AppCurves {
  static const enter  = Curves.easeOutCubic;
  static const exit   = Curves.easeInCubic;
  static const spring = Curves.elasticOut;
  static const smooth = Curves.easeInOutCubic;
}

// ─── Full Material Theme ──────────────────────────────────────────────────────

abstract class AppTheme {
  /// Real Matiks-inspired dark theme (bug 1.7 fix -- this used to be a fake
  /// alias for light()). This is the theme main.dart wires up.
  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bgPrimary,
      colorScheme:  ColorScheme.dark(
        primary: AppColors.accentPrimary,
        secondary: AppColors.accentSecondary,
        surface: AppColors.bgCard,
        error: AppColors.danger,
        onPrimary: Colors.black,
        onSecondary: Colors.white,
        onSurface: AppColors.textPrimary,
        onError: Colors.black,
      ),
      textTheme: _buildTextTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bgPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme:  IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: GoogleFonts.spaceGrotesk(
          fontSize: 18, fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgCard,
        elevation: 0,
        shadowColor: Colors.black45,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        margin: EdgeInsets.zero,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceSubtle,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide:  BorderSide(color: AppColors.borderDefault),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide:  BorderSide(color: AppColors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide:  BorderSide(color: AppColors.accentPrimary, width: 1.5),
        ),
        hintStyle: GoogleFonts.spaceGrotesk(color: AppColors.textTertiary, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.base, vertical: AppSpacing.md,
        ),
      ),
      dividerTheme:  DividerThemeData(
        color: AppColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      iconTheme:  IconThemeData(color: AppColors.textSecondary, size: 20),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.accentPrimary,
          foregroundColor: Colors.black,
          textStyle: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side:  BorderSide(color: AppColors.borderDefault, width: 1.5),
          textStyle: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.accentPrimary,
          textStyle: GoogleFonts.spaceGrotesk(fontWeight: FontWeight.w600),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accentPrimary
              : AppColors.textTertiary,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? AppColors.accentPrimary.withValues(alpha: 0.4)
              : AppColors.borderDefault,
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
      ),
      bottomSheetTheme:  BottomSheetThemeData(
        backgroundColor: AppColors.bgCard,
      ),
    );
  }

  /// Legacy light theme, kept as a fallback/reference implementation but no
  /// longer wired up in main.dart. Builds from AppColorsLight rather than
  /// the live AppColors, since AppColors is now the dark palette every
  /// widget reads directly.
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: AppColorsLight.bgPrimary,
      colorScheme: const ColorScheme.light(
        primary: AppColorsLight.accentPrimary,
        secondary: AppColorsLight.accentSecondary,
        surface: AppColorsLight.bgSecondary,
        error: AppColorsLight.danger,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColorsLight.textPrimary,
        onError: Colors.white,
      ),
      textTheme: _buildLegacyLightTextTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColorsLight.bgPrimary,
        elevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColorsLight.textPrimary),
        titleTextStyle: GoogleFonts.dmSans(
          fontSize: 18, fontWeight: FontWeight.w600,
          color: AppColorsLight.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColorsLight.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        margin: EdgeInsets.zero,
      ),
    );
  }

  static TextTheme _buildTextTheme() {
    return TextTheme(
      displayLarge: GoogleFonts.spaceGrotesk(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineLarge: GoogleFonts.spaceGrotesk(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineMedium: GoogleFonts.spaceGrotesk(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      titleLarge: GoogleFonts.spaceGrotesk(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      bodyLarge: GoogleFonts.spaceGrotesk(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textPrimary, height: 1.6),
      bodyMedium: GoogleFonts.spaceGrotesk(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.6),
      bodySmall: GoogleFonts.spaceGrotesk(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.5),
      labelSmall: GoogleFonts.spaceGrotesk(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textSecondary, letterSpacing: 0.3),
    );
  }

  static TextTheme _buildLegacyLightTextTheme() {
    return TextTheme(
      displayLarge: GoogleFonts.dmSans(fontSize: 32, fontWeight: FontWeight.w700, color: AppColorsLight.textPrimary),
      headlineLarge: GoogleFonts.dmSans(fontSize: 24, fontWeight: FontWeight.w600, color: AppColorsLight.textPrimary),
      bodyLarge: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w400, color: AppColorsLight.textPrimary, height: 1.6),
      bodyMedium: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w400, color: AppColorsLight.textSecondary, height: 1.6),
    );
  }
}
