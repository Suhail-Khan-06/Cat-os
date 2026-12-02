import 'package:cat_os/core/constants.dart';
import 'package:cat_os/core/theme/app_theme.dart';
import 'package:cat_os/core/widgets/common.dart';
import 'package:cat_os/core/widgets/controls.dart';
import 'package:cat_os/features/mocks/mock_test.dart' show kMockTags;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Regression tests for two reported bugs:
///  * selector tags stacked one per row (ChoiceTag used `Center`, which fills
///    the available width, so a Wrap gave each tag its own line);
///  * "Task deleted / Undo" never went away (a SnackBar with an action
///    persists unless `persist: false`).
void main() {
  Widget host(Widget child, {double width = 360, double textScale = 1}) =>
      MaterialApp(
        theme: AppTheme.dark(),
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      );

  // ── ChoiceTag layout ─────────────────────────────────────────────────────
  //
  // Wrapping onto a second row is correct when the tags do not fit. The bug
  // was different: each tag claimed the whole row, so even short tags stacked
  // one per line. Two properties tell them apart, and neither depends on font
  // metrics (flutter_test falls back to a wide placeholder font, so "four tags
  // fit on one row" cannot be asserted reliably):
  //   1. a tag is never much wider than its own label;
  //   2. a tag starts a new row only if it really would not have fitted.

  setUpAll(() async {
    // Real metrics when possible. If loading fails the properties below still
    // hold with the placeholder font, so the tests do not depend on it.
    try {
      Future<void> load(String family, List<String> files) async {
        final loader = FontLoader(family);
        for (final f in files) {
          loader.addFont(rootBundle.load('assets/fonts/$f'));
        }
        await loader.load();
      }

      await load('DMSans', const [
        'DMSans-Regular.ttf',
        'DMSans-Medium.ttf',
        'DMSans-SemiBold.ttf',
        'DMSans-Bold.ttf',
        'DMSans-ExtraBold.ttf',
      ]);
      await load('BarlowCondensed', const [
        'BarlowCondensed-SemiBold.ttf',
        'BarlowCondensed-Bold.ttf',
        'BarlowCondensed-ExtraBold.ttf',
      ]);
    } catch (_) {
      // Fall back to the placeholder font.
    }
  });

  const spacing = 8.0;

  /// Problems found in a laid-out Wrap of tags (empty = fine).
  List<String> wrapProblems(
    WidgetTester tester,
    List<String> labels,
    Finder Function(String label) tag, {
    required double available,
  }) {
    final problems = <String>[];
    final rects = <Rect>[];
    for (var i = 0; i < labels.length; i++) {
      final box = tag(labels[i]);
      final text = find.descendant(of: box, matching: find.text(labels[i]));
      final r = tester.getRect(box);
      final textWidth = tester.getSize(text).width;
      rects.add(r);
      // Padding + border + optional 10 dp mark + gap is well under 80 dp.
      if (r.width > textWidth + 80) {
        problems.add('"${labels[i]}" is ${r.width.toStringAsFixed(0)} dp wide '
            'for a ${textWidth.toStringAsFixed(0)} dp label');
      }
      if (r.right > available + 0.5) {
        problems.add('"${labels[i]}" ends at ${r.right.toStringAsFixed(1)}, '
            'beyond $available');
      }
      if (i > 0 && r.top > rects[i - 1].top + 0.5) {
        final needed = rects[i - 1].right + spacing + r.width;
        // Wrap starts a new row as soon as `needed` exceeds the width, even
        // by a fraction of a dp (320.2 in 320 does not fit). Only floating
        // point noise is forgiven here.
        if (needed <= available + 1e-6) {
          problems.add('"${labels[i]}" wrapped although it fits '
              '(needs ${needed.toStringAsFixed(1)} of $available)');
        }
      }
    }
    return problems;
  }

  // The real selectors of the app, with their real labels.
  final labelSets = <String, List<String>>{
    'Focus subject': [for (final s in CatSubject.values) s.shortName],
    'Focus goal': [
      for (final m in kGoalPresetMinutes) m == 0 ? 'No goal' : '$m min',
    ],
    'Finish-sheet trim': const ['-5 min', '-1 min', '+1 min', '+5 min'],
    'Mock mistakes': kMockTags,
  };

  // Common Android widths in dp, and system font scales from default to the
  // largest. The screens pad 20 dp each side.
  for (final width in const [320.0, 360.0, 393.0, 412.0]) {
    for (final scale in const [1.0, 1.3, 2.0]) {
      testWidgets('ChoiceTag selectors wrap correctly at $width dp, '
          '${(scale * 100).round()}% text', (tester) async {
        final available = width - 40;
        for (final entry in labelSets.entries) {
          await tester.pumpWidget(host(
            Wrap(
              spacing: spacing,
              children: [
                for (final l in entry.value)
                  ChoiceTag(
                    label: l,
                    selected: l == entry.value.first,
                    // The Focus subject tags carry a mark, as on the screen.
                    leading: entry.key == 'Focus subject'
                        ? const SubjectMark(CatSubject.qa)
                        : null,
                    onTap: () {},
                  ),
              ],
            ),
            width: available,
            textScale: scale,
          ));
          await tester.pump();

          final problems = wrapProblems(
            tester,
            entry.value,
            (l) => find.widgetWithText(ChoiceTag, l),
            available: available,
          );
          expect(problems, isEmpty,
              reason: '${entry.key}: ${problems.join('; ')}');
          expect(tester.takeException(), isNull, reason: entry.key);
        }
      });
    }
  }

  testWidgets('the check catches the original bug (Center inside a Wrap)',
      (tester) async {
    const labels = ['QA', 'VARC', 'DILR', 'General'];
    await tester.pumpWidget(host(
      Wrap(
        spacing: spacing,
        children: [
          for (final l in labels)
            ConstrainedBox(
              key: ValueKey(l),
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Center(child: Text(l)),
            ),
        ],
      ),
      width: 320,
    ));
    final problems = wrapProblems(
      tester,
      labels,
      (l) => find.byKey(ValueKey(l)),
      available: 320,
    );
    expect(problems, isNotEmpty,
        reason: 'a Center inside a Wrap makes every item a full row');
  });

  testWidgets('a long label wraps inside its tag instead of overflowing',
      (tester) async {
    await tester.pumpWidget(host(
      Wrap(children: [
        ChoiceTag(label: 'Poor set selection', selected: true, onTap: () {}),
      ]),
      width: 150,
      textScale: 2,
    ));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ChoiceTag)).width, lessThanOrEqualTo(150));
  });

  testWidgets('an Undo snack bar dismisses itself', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(host(Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));

    showMessage(ctx, 'Task deleted', actionLabel: 'Undo', onAction: () {});
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Task deleted'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Task deleted'), findsNothing);
  });
}
