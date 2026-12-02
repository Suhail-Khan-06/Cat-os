import '../../core/constants.dart';
import 'mock_test.dart';

/// Deterministic, explainable insights computed from the logged mocks. Pure
/// Dart and unit-tested. Nothing here is stored: it is recomputed from the
/// data every time, so it can never go stale or contradict the numbers.
class MockInsights {
  MockInsights._({
    required this.count,
    required this.latest,
    required this.previous,
    required this.totalDelta,
    required this.percentileDelta,
    required this.sectionAverages,
    required this.weakestSection,
    required this.strongestSection,
    required this.topTags,
    required this.bestPercentile,
  });

  final int count;
  final MockTest? latest;
  final MockTest? previous;

  /// latest - previous, only when both have the value.
  final double? totalDelta;
  final double? percentileDelta;

  /// Average score per section over the last [window] mocks that have it.
  final Map<CatSubject, double> sectionAverages;
  final CatSubject? weakestSection;
  final CatSubject? strongestSection;

  /// Most frequent mistake tags over the last [window] mocks.
  final List<MapEntry<String, int>> topTags;
  final double? bestPercentile;

  static const int window = 3;

  /// [newestFirst] must be ordered newest first (as the repository returns).
  factory MockInsights.compute(List<MockTest> newestFirst) {
    final latest = newestFirst.isEmpty ? null : newestFirst.first;
    final previous = newestFirst.length < 2 ? null : newestFirst[1];

    double? delta(double? a, double? b) => a == null || b == null ? null : a - b;

    final recent = newestFirst.take(window).toList();

    final averages = <CatSubject, double>{};
    for (final s in CatSubject.sections) {
      final values = recent.map((m) => m.sectionScore(s)).whereType<double>();
      if (values.isNotEmpty) {
        averages[s] = values.reduce((a, b) => a + b) / values.length;
      }
    }

    CatSubject? weakest;
    CatSubject? strongest;
    // A comparison between sections only means something with >= 2 sections.
    if (averages.length >= 2) {
      for (final e in averages.entries) {
        if (weakest == null || e.value < averages[weakest]!) weakest = e.key;
        if (strongest == null || e.value > averages[strongest]!) {
          strongest = e.key;
        }
      }
      // All equal -> no meaningful weakest section.
      if (averages[weakest]! == averages[strongest]!) {
        weakest = null;
        strongest = null;
      }
    }

    final tagCounts = <String, int>{};
    for (final m in recent) {
      for (final t in m.tags) {
        tagCounts[t] = (tagCounts[t] ?? 0) + 1;
      }
    }
    final topTags = tagCounts.entries.toList()
      ..sort((a, b) {
        final c = b.value.compareTo(a.value);
        return c != 0 ? c : a.key.compareTo(b.key);
      });

    double? best;
    for (final m in newestFirst) {
      final p = m.percentile;
      if (p != null && (best == null || p > best)) best = p;
    }

    return MockInsights._(
      count: newestFirst.length,
      latest: latest,
      previous: previous,
      totalDelta: delta(latest?.effectiveTotal, previous?.effectiveTotal),
      percentileDelta: delta(latest?.percentile, previous?.percentile),
      sectionAverages: averages,
      weakestSection: weakest,
      strongestSection: strongest,
      topTags: topTags.take(2).toList(),
      bestPercentile: best,
    );
  }
}
