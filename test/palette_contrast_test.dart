import 'package:cat_os/core/theme/app_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.x contrast ratio between two opaque colours.
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  final themes = {'dark': AppPalette.dark, 'light': AppPalette.light};

  for (final entry in themes.entries) {
    final name = entry.key;
    final p = entry.value;

    group('$name palette', () {
      test('reading text is at least 4.5:1 on bg and surface', () {
        for (final bg in [p.bg, p.surface]) {
          expect(contrast(p.text, bg), greaterThanOrEqualTo(4.5));
          expect(contrast(p.textMuted, bg), greaterThanOrEqualTo(4.5));
          expect(contrast(p.textFaint, bg), greaterThanOrEqualTo(4.5));
        }
      });

      test('accent, status and subject colours are readable as text', () {
        for (final bg in [p.bg, p.surface]) {
          for (final c in [
            p.mark,
            p.success,
            p.danger,
            p.qa,
            p.varc,
            p.dilr,
            p.general,
          ]) {
            expect(contrast(c, bg), greaterThanOrEqualTo(4.5));
          }
        }
      });

      test('primary action label is at least 7:1 on its fill', () {
        expect(contrast(p.onPrimary, p.primary), greaterThanOrEqualTo(7));
      });

      test('control outlines are at least 3:1 on bg, surface and inputs', () {
        for (final bg in [p.bg, p.surface, p.raised]) {
          expect(contrast(p.control, bg), greaterThanOrEqualTo(3));
        }
      });

      test('subject colours are distinct from each other', () {
        final colors = [p.qa, p.varc, p.dilr, p.general];
        for (var i = 0; i < colors.length; i++) {
          for (var j = i + 1; j < colors.length; j++) {
            expect(colors[i] == colors[j], isFalse);
          }
        }
      });
    });
  }
}
