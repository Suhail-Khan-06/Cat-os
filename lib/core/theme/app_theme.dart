import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

// ─── Color Palette ───────────────────────────────────────────────────────────
// Inspired by modern task management UI: light, airy, soft accent cards

abstract class AppColors {
  // Backgrounds
  static const bgPrimary    = Color(0xFFF7F7F5);   // warm off-white
  static const bgSecondary  = Color(0xFFFFFFFF);   // pure white for nav/cards
  static const bgElevated   = Color(0xFFFFFFFF);
  static const bgCard       = Color(0xFFFFFFFF);
  static const surfaceSubtle = Color(0xFFF0F0EC);

  // Accent cards (the signature colored task cards)
  static const cardGreen    = Color(0xFFCDE8B4);   // sage green card
  static const cardPurple   = Color(0xFFD4CAFF);   // soft lavender card
  static const cardYellow   = Color(0xFFF5EDBA);   // warm yellow card
  static const cardPeach    = Color(0xFFFFD9C8);   // soft peach card

  // Primary accent
  static const accentPrimary   = Color(0xFF5D5FEF);   // deep indigo
  static const accentGlow      = Color(0x155D5FEF);
  static const accentSecondary = Color(0xFF8B8EF8);   // lighter indigo

  // Semantic
  static const success       = Color(0xFF3DAB6B);
  static const successSubtle = Color(0xFFE6F5ED);
  static const warning       = Color(0xFFE9A23B);
  static const warningSubtle = Color(0xFFFFF3DC);
  static const danger        = Color(0xFFE8463C);
  static const dangerSubtle  = Color(0xFFFFECEB);

  // Text
  static const textPrimary   = Color(0xFF1A1A2E);   // near-black navy
  static const textSecondary = Color(0xFF6B6B80);   // mid gray
  static const textTertiary  = Color(0xFFABABBF);   // light gray

  // Borders
  static const borderSubtle  = Color(0xFFEEEEEB);
  static const borderDefault = Color(0xFFDDDDDA);
  static const borderMuted   = Color(0xFFCCCCC8);

  // Heatmap
  static const heatmapEmpty  = Color(0xFFEEEEEB);
  static const heatmapLevel1 = Color(0xFFCDE8B4);
  static const heatmapLevel2 = Color(0xFF9ED97A);
  static const heatmapLevel3 = Color(0xFF6CC644);
  static const heatmapLevel4 = Color(0xFF4AA824);
  static const heatmapLevel5 = Color(0xFF2E8A0C);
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

abstract class AppRadius {
  static const double xs   = 6.0;
  static const double sm   = 10.0;
  static const double md   = 14.0;
  static const double lg   = 20.0;
  static const double xl   = 24.0;
  static const double full = 999.0;
}

// ─── Typography ───────────────────────────────────────────────────────────────

abstract class AppTextStyles {
  static TextStyle display(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 32, fontWeight: FontWeight.w700,
        height: 1.2, color: AppColors.textPrimary,
      );

  static TextStyle h1(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 24, fontWeight: FontWeight.w600,
        height: 1.3, color: AppColors.textPrimary,
      );

  static TextStyle h2(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 20, fontWeight: FontWeight.w600,
        height: 1.35, color: AppColors.textPrimary,
      );

  static TextStyle h3(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 16, fontWeight: FontWeight.w600,
        height: 1.4, color: AppColors.textPrimary,
      );

  static TextStyle body(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 14, fontWeight: FontWeight.w400,
        height: 1.6, color: AppColors.textPrimary,
      );

  static TextStyle caption(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 12, fontWeight: FontWeight.w400,
        height: 1.5, color: AppColors.textSecondary,
      );

  static TextStyle label(BuildContext context) => GoogleFonts.dmSans(
        fontSize: 11, fontWeight: FontWeight.w500,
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
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);

    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bgPrimary,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accentPrimary,
        secondary: AppColors.accentSecondary,
        surface: AppColors.bgSecondary,
        error: AppColors.danger,
        onPrimary: Colors.white,
        onSecondary: Colors.white,
        onSurface: AppColors.textPrimary,
        onError: Colors.white,
      ),
      textTheme: _buildTextTheme(),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.bgPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
        titleTextStyle: GoogleFonts.dmSans(
          fontSize: 18, fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
        systemOverlayStyle: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgCard,
        elevation: 0,
        shadowColor: Colors.black12,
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
          borderSide: const BorderSide(color: AppColors.borderDefault),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.borderDefault),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: const BorderSide(color: AppColors.accentPrimary, width: 1.5),
        ),
        hintStyle: GoogleFonts.dmSans(color: AppColors.textTertiary, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.base, vertical: AppSpacing.md,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      iconTheme: const IconThemeData(color: AppColors.textSecondary, size: 20),
    );
  }

  // keep legacy dark() alias so main.dart still compiles unchanged
  static ThemeData dark() => light();

  static TextTheme _buildTextTheme() {
    return TextTheme(
      displayLarge: GoogleFonts.dmSans(fontSize: 32, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
      headlineLarge: GoogleFonts.dmSans(fontSize: 24, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      headlineMedium: GoogleFonts.dmSans(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      titleLarge: GoogleFonts.dmSans(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      bodyLarge: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textPrimary, height: 1.6),
      bodyMedium: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.6),
      bodySmall: GoogleFonts.dmSans(fontSize: 12, fontWeight: FontWeight.w400, color: AppColors.textSecondary, height: 1.5),
      labelSmall: GoogleFonts.dmSans(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textSecondary, letterSpacing: 0.3),
    );
  }
}
