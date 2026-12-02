import 'package:material_ui/material_ui.dart';

import '../constants.dart';

/// Semantic colour tokens (see DESIGN_SYSTEM.md section 4). Widgets read these
/// through `context.pal` and never hard-code a colour, so light and dark (and
/// any future theme) are decided in this one file.
///
/// Identity: a highlighter on a dark desk. Charcoal surfaces, one yellow
/// signal colour, and subject colours that are always paired with a shape and
/// a text label.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.bg,
    required this.surface,
    required this.raised,
    required this.line,
    required this.control,
    required this.text,
    required this.textMuted,
    required this.textFaint,
    required this.primary,
    required this.onPrimary,
    required this.mark,
    required this.success,
    required this.danger,
    required this.qa,
    required this.varc,
    required this.dilr,
    required this.general,
  });

  /// Screen background.
  final Color bg;

  /// Sheets, dialogs and the few genuinely grouped panels.
  final Color surface;

  /// Inputs, pressed rows, empty chart cells.
  final Color raised;

  /// Hairline between rows. Decorative: carries no information on its own.
  final Color line;

  /// Outline of inputs, checkboxes and unselected segments (>= 3:1 on `bg`).
  final Color control;

  final Color text;
  final Color textMuted;
  final Color textFaint;

  /// The one primary action per screen, and its label colour.
  final Color primary;
  final Color onPrimary;

  /// Accent for data marks and accent text on `bg` / `surface`.
  final Color mark;

  final Color success;
  final Color danger;
  final Color qa;
  final Color varc;
  final Color dilr;
  final Color general;

  Color subject(CatSubject s) {
    switch (s) {
      case CatSubject.qa:
        return qa;
      case CatSubject.varc:
        return varc;
      case CatSubject.dilr:
        return dilr;
      case CatSubject.general:
        return general;
    }
  }

  /// Faint fill used for selected states and the unfilled part of rulers.
  Color get markSoft => mark.withValues(alpha: 0.16);

  static const AppPalette dark = AppPalette(
    bg: Color(0xFF0F1114),
    surface: Color(0xFF171A1E),
    raised: Color(0xFF1F2328),
    line: Color(0xFF2C3138),
    control: Color(0xFF69717C),
    text: Color(0xFFF4F5F7),
    textMuted: Color(0xFFA9AFB8),
    textFaint: Color(0xFF8C939D),
    primary: Color(0xFFFFD93D),
    onPrimary: Color(0xFF14120A),
    mark: Color(0xFFFFD93D),
    success: Color(0xFF5BD68C),
    danger: Color(0xFFFF7070),
    qa: Color(0xFF6EA8FF),
    varc: Color(0xFFFF8FA6),
    dilr: Color(0xFF3DD6B5),
    general: Color(0xFFA0A7B1),
  );

  static const AppPalette light = AppPalette(
    bg: Color(0xFFF2F3F5),
    surface: Color(0xFFFFFFFF),
    raised: Color(0xFFE8EAED),
    line: Color(0xFFD8DBE0),
    control: Color(0xFF757D88),
    text: Color(0xFF14161A),
    textMuted: Color(0xFF4A515A),
    textFaint: Color(0xFF626A74),
    primary: Color(0xFF14161A),
    onPrimary: Color(0xFFFFD93D),
    mark: Color(0xFF8A6600),
    success: Color(0xFF17794A),
    danger: Color(0xFFC62F2F),
    qa: Color(0xFF1F55C4),
    varc: Color(0xFFB8254B),
    dilr: Color(0xFF0A7561),
    general: Color(0xFF59616B),
  );

  @override
  AppPalette copyWith({
    Color? bg,
    Color? surface,
    Color? raised,
    Color? line,
    Color? control,
    Color? text,
    Color? textMuted,
    Color? textFaint,
    Color? primary,
    Color? onPrimary,
    Color? mark,
    Color? success,
    Color? danger,
    Color? qa,
    Color? varc,
    Color? dilr,
    Color? general,
  }) {
    return AppPalette(
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      raised: raised ?? this.raised,
      line: line ?? this.line,
      control: control ?? this.control,
      text: text ?? this.text,
      textMuted: textMuted ?? this.textMuted,
      textFaint: textFaint ?? this.textFaint,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      mark: mark ?? this.mark,
      success: success ?? this.success,
      danger: danger ?? this.danger,
      qa: qa ?? this.qa,
      varc: varc ?? this.varc,
      dilr: dilr ?? this.dilr,
      general: general ?? this.general,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      raised: l(raised, other.raised),
      line: l(line, other.line),
      control: l(control, other.control),
      text: l(text, other.text),
      textMuted: l(textMuted, other.textMuted),
      textFaint: l(textFaint, other.textFaint),
      primary: l(primary, other.primary),
      onPrimary: l(onPrimary, other.onPrimary),
      mark: l(mark, other.mark),
      success: l(success, other.success),
      danger: l(danger, other.danger),
      qa: l(qa, other.qa),
      varc: l(varc, other.varc),
      dilr: l(dilr, other.dilr),
      general: l(general, other.general),
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get pal => Theme.of(this).extension<AppPalette>()!;
  TextTheme get text => Theme.of(this).textTheme;

  /// True when the system asks for no animation.
  bool get reduceMotion => MediaQuery.of(this).disableAnimations;
}

/// Spacing scale (4 dp base). Use these instead of magic numbers.
abstract class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Horizontal padding of every screen.
  static const double screen = 20;
}

/// Corner radii. Deliberately small: nothing is a pill except the switch.
abstract class Radii {
  static const double sm = 4;
  static const double md = 10;
  static const double lg = 16;
}

/// Widest content column on large screens.
const double kMaxContentWidth = 560;
