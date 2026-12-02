import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';

/// Rectangular selectable tag for subjects, goals and mock issue tags.
/// Selection is shown by outline weight + fill + bold label, not by colour
/// alone. The tap area is 48 dp tall even though the tag is drawn 40 dp.
class ChoiceTag extends StatelessWidget {
  const ChoiceTag({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leading,
  });

  final String label;
  final bool selected;

  /// Null disables the tag.
  final VoidCallback? onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final enabled = onTap != null;
    final fg = selected ? p.text : (enabled ? p.textMuted : p.textFaint);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          // Not `Center`: Center expands to the full available width, so inside
          // a Wrap every tag claimed a whole row and the tags stacked
          // vertically. widthFactor/heightFactor 1 make Align wrap its child.
          child: Align(
            widthFactor: 1,
            heightFactor: 1,
            child: AnimatedContainer(
              duration: context.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 140),
              // minHeight (not a fixed height) so a long label can wrap onto a
              // second line at large text sizes instead of overflowing.
              constraints: const BoxConstraints(minHeight: 40),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: selected ? p.raised : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.sm),
                border: Border.all(
                  color: selected ? p.mark : p.control,
                  width: selected ? 1.75 : 1.25,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 8)],
                  // Flexible: ChoiceTag is only used inside a Wrap, which gives
                  // it a bounded width, so a label wider than the row wraps.
                  Flexible(
                    child: Text(
                      label,
                      style: context.text.labelMedium!.copyWith(
                        color: fg,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Equal-width text segments with an underline on the selected one. Used for
/// range selectors and for switching views inside a screen.
class SegmentBar<T> extends StatelessWidget {
  const SegmentBar({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// (value, label) pairs in display order.
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(
        children: [
          for (final (v, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: v == value,
                label: label,
                excludeSemantics: true,
                onTap: () => onChanged(v),
                child: InkWell(
                  onTap: () => onChanged(v),
                  child: SizedBox(
                    height: 48,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          label,
                          style: context.text.labelLarge!.copyWith(
                            color: v == value ? p.text : p.textMuted,
                            fontWeight:
                                v == value ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                        if (v == value)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(height: 3, color: p.mark),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A row of tick marks filled up to [progress] (0..1; above 1 renders full).
/// Every [emphasizeEvery]-th tick is taller. Used for the daily target, the
/// focus goal and the revision ladder. Announces its value to screen readers.
class Ruler extends StatelessWidget {
  const Ruler({
    super.key,
    required this.progress,
    this.height = 28,
    this.tickSpacing = 7,
    this.emphasizeEvery = 5,
    this.color,
    this.semanticLabel,
  });

  final double progress;
  final double height;
  final double tickSpacing;
  final int emphasizeEvery;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final target = progress.isNaN ? 0.0 : progress.clamp(0.0, 1.0).toDouble();
    final on = color ?? p.mark;
    return Semantics(
      label: semanticLabel,
      value: '${(target * 100).round()} percent',
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: target),
            duration: context.reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) => CustomPaint(
              painter: _RulerPainter(
                progress: value,
                spacing: tickSpacing,
                every: emphasizeEvery < 1 ? 1 : emphasizeEvery,
                on: on,
                off: p.control.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter({
    required this.progress,
    required this.spacing,
    required this.every,
    required this.on,
    required this.off,
  });

  final double progress;
  final double spacing;
  final int every;
  final Color on;
  final Color off;

  @override
  void paint(Canvas canvas, Size size) {
    final ticks = math.max(2, (size.width / spacing).floor());
    final step = size.width / ticks;
    final filled = progress <= 0
        ? 0
        : (progress >= 1 ? ticks : math.max(1, (progress * ticks).floor()));
    final paint = Paint()
      ..strokeWidth = 2
      ..isAntiAlias = true;
    for (var i = 0; i < ticks; i++) {
      final long = i % every == 0;
      final h = long ? size.height : size.height * 0.58;
      final x = step * i + step / 2;
      paint.color = i < filled ? on : off;
      canvas.drawLine(Offset(x, size.height), Offset(x, size.height - h), paint);
    }
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.progress != progress ||
      old.spacing != spacing ||
      old.on != on ||
      old.off != off;
}

/// Square checkbox with a 48 dp tap target (the Material one is round-ish and
/// small). Reports itself as a checkbox to screen readers.
class SquareCheck extends StatelessWidget {
  const SquareCheck({
    super.key,
    required this.value,
    required this.onChanged,
    required this.label,
  });

  final bool value;
  final VoidCallback onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      checked: value,
      label: label,
      excludeSemantics: true,
      onTap: onChanged,
      child: InkWell(
        onTap: onChanged,
        borderRadius: BorderRadius.circular(Radii.sm),
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: context.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 120),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: value ? p.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(Radii.sm),
                border: Border.all(
                  color: value ? p.primary : p.control,
                  width: 1.75,
                ),
              ),
              child: value
                  ? Icon(Icons.check_rounded, size: 18, color: p.onPrimary)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
