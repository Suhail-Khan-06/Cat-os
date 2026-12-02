import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_palette.dart';

TextPainter _measure(
  String text,
  TextStyle style,
  TextScaler scaler, {
  double maxWidth = double.infinity,
}) {
  return TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
}

/// Vertical bar chart with a zero baseline, a labelled maximum and an optional
/// dashed target line. [values] are in one unit (hours); the latest bar is
/// drawn at full strength, earlier ones slightly lighter.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    this.labels = const [],
    this.labelEvery = 1,
    this.height = 160,
    this.targetValue,
    this.targetLabel,
    this.formatAxis,
    this.semanticLabel,
  });

  final List<double> values;
  final List<String> labels;
  final int labelEvery;
  final double height;

  /// Same unit as [values]; drawn as a dashed line.
  final double? targetValue;
  final String? targetLabel;

  /// Formats the maximum shown top-left, e.g. `(v) => '${v.round()}h'`.
  final String Function(double)? formatAxis;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _BarPainter(
              values: values,
              labels: labels,
              labelEvery: labelEvery < 1 ? 1 : labelEvery,
              target: targetValue,
              targetLabel: targetLabel,
              formatAxis: formatAxis,
              bar: p.mark,
              baseline: p.control,
              empty: p.line,
              textColor: p.textMuted,
              scaler: MediaQuery.textScalerOf(context),
              labelStyle: context.text.bodySmall!.copyWith(fontSize: 11.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.values,
    required this.labels,
    required this.labelEvery,
    required this.target,
    required this.targetLabel,
    required this.formatAxis,
    required this.bar,
    required this.baseline,
    required this.empty,
    required this.textColor,
    required this.scaler,
    required this.labelStyle,
  });

  final List<double> values;
  final List<String> labels;
  final int labelEvery;
  final double? target;
  final String? targetLabel;
  final String Function(double)? formatAxis;
  final Color bar;
  final Color baseline;
  final Color empty;
  final Color textColor;
  final TextScaler scaler;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final style = labelStyle.copyWith(color: textColor);
    final labelH =
        labels.isEmpty ? 0.0 : _measure('0', style, scaler).height + 6;
    final topPad = _measure('0', style, scaler).height + 4;
    final chartH = size.height - labelH;
    final usable = math.max(1.0, chartH - topPad);

    final maxData = values.fold<double>(0, math.max);
    final maxV = math.max(maxData, target ?? 0);

    canvas.drawLine(
      Offset(0, chartH),
      Offset(size.width, chartH),
      Paint()
        ..color = baseline.withValues(alpha: 0.6)
        ..strokeWidth = 1,
    );

    if (maxV > 0 && formatAxis != null) {
      _measure(formatAxis!(maxV), style, scaler).paint(canvas, Offset.zero);
    }

    final slot = size.width / values.length;
    final barW = math.min(slot * 0.62, 30.0);

    for (var i = 0; i < values.length; i++) {
      final cx = slot * i + slot / 2;
      final v = values[i];
      final isLast = i == values.length - 1;
      final h = maxV <= 0 ? 0.0 : (v / maxV) * usable;
      if (v <= 0 || h < 2) {
        canvas.drawRect(
          Rect.fromLTWH(cx - barW / 2, chartH - 2, barW, 2),
          Paint()..color = empty,
        );
      } else {
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            Rect.fromLTWH(cx - barW / 2, chartH - h, barW, h),
            topLeft: const Radius.circular(2),
            topRight: const Radius.circular(2),
          ),
          Paint()..color = isLast ? bar : bar.withValues(alpha: 0.78),
        );
      }

      if (labels.length == values.length && (i % labelEvery == 0 || isLast)) {
        final tp = _measure(labels[i], style, scaler, maxWidth: slot * labelEvery);
        tp.paint(canvas, Offset(cx - tp.width / 2, chartH + 4));
      }
    }

    if (target != null && target! > 0 && maxV > 0) {
      final y = chartH - (target! / maxV) * usable;
      final dash = Paint()
        ..color = textColor
        ..strokeWidth = 1;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 4, size.width), y), dash);
      }
      if (targetLabel != null) {
        final tp = _measure(targetLabel!, style, scaler);
        tp.paint(canvas, Offset(size.width - tp.width, y - tp.height - 1));
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.values != values ||
      old.labels != labels ||
      old.target != target ||
      old.bar != bar ||
      old.textColor != textColor ||
      old.scaler != scaler;
}

/// Line chart for sparse series: `null` entries are gaps (a mock without a
/// percentile). The y range is fitted to the data; first and last x labels
/// are drawn when [xLabels] is given.
class TrendLineChart extends StatelessWidget {
  const TrendLineChart({
    super.key,
    required this.values,
    required this.format,
    this.xLabels,
    this.height = 150,
    this.semanticLabel,
  });

  final List<double?> values;
  final String Function(double) format;
  final List<String>? xLabels;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: CustomPaint(
            painter: _LinePainter(
              values: values,
              format: format,
              xLabels: xLabels,
              line: p.mark,
              grid: p.line,
              dotRing: p.bg,
              textColor: p.textMuted,
              scaler: MediaQuery.textScalerOf(context),
              labelStyle: context.text.bodySmall!.copyWith(fontSize: 11.5),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.values,
    required this.format,
    required this.xLabels,
    required this.line,
    required this.grid,
    required this.dotRing,
    required this.textColor,
    required this.scaler,
    required this.labelStyle,
  });

  final List<double?> values;
  final String Function(double) format;
  final List<String>? xLabels;
  final Color line;
  final Color grid;
  final Color dotRing;
  final Color textColor;
  final TextScaler scaler;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final present = values.whereType<double>().toList();
    if (present.isEmpty) return;
    final style = labelStyle.copyWith(color: textColor);

    var lo = present.reduce(math.min);
    var hi = present.reduce(math.max);
    if (hi - lo < 1e-9) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * 0.15;
    lo -= pad;
    hi += pad;

    var gutter = 0.0;
    final yTexts = <TextPainter>[];
    for (var g = 0; g < 3; g++) {
      final v = hi - (hi - lo) * g / 2;
      final tp = _measure(format(v), style, scaler);
      gutter = math.max(gutter, tp.width);
      yTexts.add(tp);
    }
    final leftGutter = gutter + 8;
    const topPad = 8.0;
    final bottomPad =
        xLabels == null ? 8.0 : _measure('0', style, scaler).height + 12;
    final w = size.width - leftGutter - 8;
    final h = size.height - topPad - bottomPad;

    double xAt(int i) =>
        leftGutter + (values.length == 1 ? w / 2 : w * i / (values.length - 1));
    double yAt(double v) => topPad + h * (1 - (v - lo) / (hi - lo));

    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var g = 0; g < 3; g++) {
      final y = topPad + h * g / 2;
      canvas.drawLine(Offset(leftGutter, y), Offset(size.width, y), gridPaint);
      yTexts[g].paint(canvas, Offset(0, y - yTexts[g].height / 2));
    }

    final linePaint = Paint()
      ..color = line
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    Path? path;
    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) {
        if (path != null) canvas.drawPath(path, linePaint);
        path = null;
        continue;
      }
      final pt = Offset(xAt(i), yAt(v));
      if (path == null) {
        path = Path()..moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    if (path != null) canvas.drawPath(path, linePaint);

    for (var i = 0; i < values.length; i++) {
      final v = values[i];
      if (v == null) continue;
      final c = Offset(xAt(i), yAt(v));
      canvas.drawCircle(c, 6, Paint()..color = dotRing);
      canvas.drawCircle(c, 4, Paint()..color = line);
    }

    final labels = xLabels;
    if (labels != null && labels.length == values.length && labels.isNotEmpty) {
      final first = _measure(labels.first, style, scaler);
      first.paint(canvas, Offset(leftGutter, size.height - first.height));
      if (labels.length > 1) {
        final last = _measure(labels.last, style, scaler);
        last.paint(
            canvas, Offset(size.width - last.width, size.height - last.height));
      }
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values ||
      old.line != line ||
      old.grid != grid ||
      old.textColor != textColor ||
      old.scaler != scaler;
}

/// Consistency grid: one column per week (Monday-first), one cell per day,
/// intensity relative to the daily target. Supplementary: the screen also
/// states the number of days studied in text.
class StudyHeatmap extends StatelessWidget {
  const StudyHeatmap({
    super.key,
    required this.secondsByDay,
    required this.today,
    required this.targetSeconds,
    this.weeks = 16,
  });

  final Map<DateTime, int> secondsByDay;
  final DateTime today;
  final int targetSeconds;
  final int weeks;

  static int level(int seconds, int target) {
    if (seconds <= 0) return 0;
    if (target <= 0) return 4;
    final r = seconds / target;
    if (r < 0.25) return 1;
    if (r < 0.5) return 2;
    if (r < 1) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final firstMonday = DateTime(
        today.year, today.month, today.day - (today.weekday - 1) - 7 * (weeks - 1));

    const gap = 3.0;
    Color colorFor(int lvl) {
      switch (lvl) {
        case 0:
          return p.raised;
        case 1:
          return p.mark.withValues(alpha: 0.35);
        case 2:
          return p.mark.withValues(alpha: 0.55);
        case 3:
          return p.mark.withValues(alpha: 0.78);
        default:
          return p.mark;
      }
    }

    final studiedDays = secondsByDay.entries
        .where((e) =>
            !e.key.isBefore(firstMonday) && !e.key.isAfter(today) && e.value > 0)
        .length;

    return Semantics(
      label: 'Consistency grid for the last $weeks weeks: '
          '$studiedDays days studied.',
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(builder: (context, c) {
              final cell = ((c.maxWidth - gap * (weeks - 1)) / weeks)
                  .clamp(4.0, 22.0)
                  .toDouble();
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (var w = 0; w < weeks; w++)
                    Column(
                      children: [
                        for (var d = 0; d < 7; d++)
                          Builder(builder: (_) {
                            final day = DateTime(firstMonday.year,
                                firstMonday.month, firstMonday.day + 7 * w + d);
                            final future = day.isAfter(today);
                            final secs = secondsByDay[day] ?? 0;
                            return Container(
                              width: cell,
                              height: cell,
                              margin: EdgeInsets.only(bottom: d == 6 ? 0 : gap),
                              decoration: BoxDecoration(
                                color: future
                                    ? Colors.transparent
                                    : colorFor(level(secs, targetSeconds)),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            );
                          }),
                      ],
                    ),
                ],
              );
            }),
            const SizedBox(height: Gap.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('Less', style: context.text.bodySmall),
                const SizedBox(width: 6),
                for (var l = 0; l < 5; l++)
                  Container(
                    width: 12,
                    height: 12,
                    margin: const EdgeInsets.only(right: 3),
                    decoration: BoxDecoration(
                      color: colorFor(l),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                const SizedBox(width: 3),
                Text('More', style: context.text.bodySmall),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One horizontal bar split into proportional segments (section balance).
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.segments, this.semanticLabel});

  /// (colour, weight). Segments with weight <= 0 are skipped.
  final List<(Color, double)> segments;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final visible = [for (final s in segments) if (s.$2 > 0) s];
    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          height: 12,
          child: Row(
            children: [
              for (var i = 0; i < visible.length; i++) ...[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  flex: math.max(1, (visible[i].$2 * 1000).round()),
                  child: Container(color: visible[i].$1),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
