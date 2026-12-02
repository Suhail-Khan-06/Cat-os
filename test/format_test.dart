import 'package:cat_os/core/format.dart';
import 'package:cat_os/core/widgets/charts.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatDuration', () {
    expect(formatDuration(0), '0m');
    expect(formatDuration(59), '0m');
    expect(formatDuration(45 * 60), '45m');
    expect(formatDuration(3600 + 5 * 60), '1h 05m');
    expect(formatDuration(-10), '0m');
  });

  test('formatClock', () {
    expect(formatClock(0), '00:00');
    expect(formatClock(5 * 60 + 7), '05:07');
    expect(formatClock(3600 + 5 * 60 + 7), '1:05:07');
  });

  test('formatScore', () {
    expect(formatScore(60), '60');
    expect(formatScore(61.5), '61.5');
    expect(formatScore(-4), '-4');
    expect(formatScore(81.26), '81.3');
  });

  test('greetingFor covers the whole day', () {
    for (var h = 0; h < 24; h++) {
      expect(greetingFor(DateTime(2026, 1, 1, h)), isNotEmpty);
    }
    expect(greetingFor(DateTime(2026, 1, 1, 9)), 'Good morning');
  });

  test('heatmap level thresholds', () {
    expect(StudyHeatmap.level(0, 3600), 0);
    expect(StudyHeatmap.level(300, 3600), 1);
    expect(StudyHeatmap.level(1000, 3600), 2);
    expect(StudyHeatmap.level(1800, 3600), 3);
    expect(StudyHeatmap.level(3000, 3600), 3);
    expect(StudyHeatmap.level(3600, 3600), 4);
    expect(StudyHeatmap.level(10, 0), 4);
  });

  test('formatAxisHours', () {
    expect(formatAxisHours(3), '3h');
    expect(formatAxisHours(3.24), '3.2h');
    expect(formatAxisHours(0.5), '0.5h');
    expect(formatAxisHours(12.4), '12h');
  });
}
