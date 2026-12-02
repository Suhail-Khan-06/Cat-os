import 'package:cat_os/core/constants.dart';
import 'package:cat_os/features/mocks/mock_insights.dart';
import 'package:cat_os/features/mocks/mock_test.dart';
import 'package:flutter_test/flutter_test.dart';

MockTest mock(
  String id,
  DateTime day, {
  double? total,
  double? pct,
  double? qa,
  double? varc,
  double? dilr,
  List<String> tags = const [],
}) {
  return MockTest(
    id: id,
    name: id,
    takenOn: day,
    totalScore: total,
    percentile: pct,
    qaScore: qa,
    varcScore: varc,
    dilrScore: dilr,
    tags: tags,
    createdAt: day,
    updatedAt: day,
  );
}

void main() {
  test('no mocks: nothing is claimed', () {
    final i = MockInsights.compute(const []);
    expect(i.count, 0);
    expect(i.latest, isNull);
    expect(i.weakestSection, isNull);
    expect(i.bestPercentile, isNull);
    expect(i.topTags, isEmpty);
  });

  test('deltas compare the two newest mocks', () {
    final i = MockInsights.compute([
      mock('b', DateTime(2026, 6, 8), total: 80, pct: 90),
      mock('a', DateTime(2026, 6, 1), total: 70, pct: 85),
    ]);
    expect(i.totalDelta, 10);
    expect(i.percentileDelta, 5);
  });

  test('delta is null when the previous mock lacks that value', () {
    final i = MockInsights.compute([
      mock('b', DateTime(2026, 6, 8), pct: 90),
      mock('a', DateTime(2026, 6, 1), total: 70),
    ]);
    expect(i.percentileDelta, isNull);
    expect(i.totalDelta, isNull);
  });

  test('weakest section needs at least two sections with data', () {
    final one = MockInsights.compute([mock('a', DateTime(2026, 6, 1), qa: 20)]);
    expect(one.weakestSection, isNull);

    final two = MockInsights.compute([
      mock('a', DateTime(2026, 6, 1), qa: 20, varc: 35, dilr: 10),
    ]);
    expect(two.weakestSection, CatSubject.dilr);
    expect(two.strongestSection, CatSubject.varc);
  });

  test('best percentile ignores missing values', () {
    final i = MockInsights.compute([
      mock('c', DateTime(2026, 6, 15), total: 60),
      mock('b', DateTime(2026, 6, 8), pct: 92.5),
      mock('a', DateTime(2026, 6, 1), pct: 88),
    ]);
    expect(i.bestPercentile, 92.5);
  });

  test('top tags only look at the most recent window', () {
    final i = MockInsights.compute([
      mock('d', DateTime(2026, 6, 22), tags: ['Silly mistakes']),
      mock('c', DateTime(2026, 6, 15), tags: ['Silly mistakes', 'Time pressure']),
      mock('b', DateTime(2026, 6, 8), tags: ['Silly mistakes']),
      mock('a', DateTime(2026, 6, 1), tags: ['Time pressure', 'Time pressure']),
    ]);
    expect(i.topTags.first.key, 'Silly mistakes');
    expect(i.topTags.first.value, 3);
  });

  test('effectiveTotal falls back to the sum of section scores', () {
    expect(mock('a', DateTime(2026, 6, 1), qa: 10, varc: 20).effectiveTotal, 30);
    expect(mock('a', DateTime(2026, 6, 1), total: 5, qa: 10).effectiveTotal, 5);
    expect(mock('a', DateTime(2026, 6, 1)).effectiveTotal, isNull);
  });
}
