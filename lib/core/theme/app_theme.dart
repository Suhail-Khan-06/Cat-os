// ignore: unnecessary_import
import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';

import 'app_palette.dart';

/// Reading text (bundled DM Sans).
const String kFontFamily = 'DMSans';

/// Numbers and titles (bundled Barlow Condensed). Has a real `tnum` feature,
/// which DM Sans does not, so every changing number uses this family.
const String kDisplayFamily = 'BarlowCondensed';

/// Style for a number that changes or is compared (durations, scores).
/// Tabular figures keep digits the same width so nothing jitters.
TextStyle numberStyle(
  BuildContext context, {
  double size = 20,
  FontWeight weight = FontWeight.w700,
  Color? color,
}) {
  return TextStyle(
    fontFamily: kDisplayFamily,
    fontSize: size,
    fontWeight: weight,
    height: 1.1,
    color: color ?? context.pal.text,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

abstract class AppTheme {
  static ThemeData dark() => _build(AppPalette.dark, Brightness.dark);
  static ThemeData light() => _build(AppPalette.light, Brightness.light);

  static ThemeData _build(AppPalette p, Brightness brightness) {
    final scheme = ColorScheme(
      brightness: brightness,
      primary: p.primary,
      onPrimary: p.onPrimary,
      secondary: p.mark,
      onSecondary: p.bg,
      error: p.danger,
      onError: brightness == Brightness.dark ? Colors.black : Colors.white,
      surface: p.bg,
      onSurface: p.text,
      onSurfaceVariant: p.textMuted,
      outline: p.control,
      outlineVariant: p.line,
      surfaceContainerLowest: p.bg,
      surfaceContainerLow: p.bg,
      surfaceContainer: p.surface,
      surfaceContainerHigh: p.surface,
      surfaceContainerHighest: p.raised,
    );

    final textTheme = _textTheme(p);
    final radius = BorderRadius.circular(Radii.md);

    OutlineInputBorder border(Color c, double w) => OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: c, width: w),
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: kFontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      extensions: <ThemeExtension<dynamic>>[p],
      dividerTheme: DividerThemeData(color: p.line, thickness: 1, space: 1),
      splashFactory: InkRipple.splashFactory,
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.mark,
        selectionColor: p.markSoft,
        selectionHandleColor: p.mark,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: p.bg,
        foregroundColor: p.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleSpacing: 0,
        titleTextStyle: textTheme.headlineMedium,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.raised,
          disabledForegroundColor: p.textFaint,
          minimumSize: const Size(64, 52),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          disabledForegroundColor: p.textFaint,
          minimumSize: const Size(64, 52),
          side: BorderSide(color: p.control, width: 1.25),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.mark,
          disabledForegroundColor: p.textFaint,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: p.text,
          minimumSize: const Size(48, 48),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.raised,
        labelStyle: textTheme.bodyMedium!.copyWith(color: p.textMuted),
        floatingLabelStyle: textTheme.labelMedium!.copyWith(color: p.textMuted),
        hintStyle: textTheme.bodyMedium!.copyWith(color: p.textFaint),
        errorStyle: textTheme.bodySmall!.copyWith(color: p.danger),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
        border: border(p.control, 1.25),
        enabledBorder: border(p.control, 1.25),
        disabledBorder: border(p.line, 1),
        focusedBorder: border(p.mark, 2),
        errorBorder: border(p.danger, 1.5),
        focusedErrorBorder: border(p.danger, 2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.control,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.lg)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.raised,
        contentTextStyle: textTheme.bodyMedium,
        actionTextColor: p.mark,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: p.line),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.onPrimary : p.control),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.primary : p.raised),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.primary : p.control),
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
        side: BorderSide(color: p.control, width: 1.75),
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? p.primary : Colors.transparent),
        checkColor: WidgetStateProperty.all(p.onPrimary),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.mark,
        inactiveTrackColor: p.raised,
        thumbColor: p.mark,
        overlayColor: p.markSoft,
        valueIndicatorColor: p.raised,
        valueIndicatorTextStyle: textTheme.labelMedium,
        trackHeight: 4,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textMuted,
        textColor: p.text,
        minVerticalPadding: Gap.sm,
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.screen),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: p.line),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: p.mark),
    );
  }

  static TextTheme _textTheme(AppPalette p) {
    TextStyle body(double size, FontWeight w,
            {double? height, double? spacing, Color? color}) =>
        TextStyle(
          fontFamily: kFontFamily,
          fontSize: size,
          fontWeight: w,
          height: height,
          letterSpacing: spacing,
          color: color ?? p.text,
        );

    TextStyle display(double size, FontWeight w,
            {double height = 1.0, double spacing = 0, bool tabular = false}) =>
        TextStyle(
          fontFamily: kDisplayFamily,
          fontSize: size,
          fontWeight: w,
          height: height,
          letterSpacing: spacing,
          color: p.text,
          fontFeatures:
              tabular ? const [FontFeature.tabularFigures()] : null,
        );

    return TextTheme(
      displayLarge:
          display(112, FontWeight.w800, height: 0.95, spacing: -1, tabular: true),
      displayMedium:
          display(72, FontWeight.w800, height: 0.95, spacing: -0.5, tabular: true),
      displaySmall: display(40, FontWeight.w700, height: 1.0, tabular: true),
      headlineLarge: display(36, FontWeight.w700, height: 1.05),
      headlineMedium: display(28, FontWeight.w700, height: 1.1),
      headlineSmall: display(22, FontWeight.w600, height: 1.15, spacing: 0.1),
      titleLarge: body(20, FontWeight.w700, height: 1.2),
      titleMedium: body(16, FontWeight.w600, height: 1.25),
      titleSmall: body(14, FontWeight.w600, height: 1.25),
      bodyLarge: body(16, FontWeight.w400, height: 1.4),
      bodyMedium: body(14, FontWeight.w400, height: 1.4),
      bodySmall: body(12.5, FontWeight.w400, height: 1.35, color: p.textMuted),
      labelLarge: body(15, FontWeight.w700, height: 1.2),
      labelMedium: body(13, FontWeight.w600, height: 1.2),
      labelSmall: body(12, FontWeight.w500, height: 1.2),
    );
  }
}
