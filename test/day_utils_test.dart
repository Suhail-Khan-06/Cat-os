import 'package:cat_os/core/time/day_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('day arithmetic', () {
    test('dayOf drops the time part', () {
      expect(dayOf(DateTime(2026, 3, 5, 23, 59, 59)), DateTime(2026, 3, 5));
    });

    test('addDays crosses month and year boundaries', () {
      expect(addDays(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
      expect(addDays(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
      expect(addDays(DateTime(2028, 3, 1), -1), DateTime(2028, 2, 29));
    });

    test('daysBetween counts calendar days, not 24 h blocks', () {
      expect(daysBetween(DateTime(2026, 5, 1), DateTime(2026, 5, 1)), 0);
      expect(daysBetween(DateTime(2026, 5, 1), DateTime(2026, 5, 8)), 7);
      expect(daysBetween(DateTime(2026, 5, 8), DateTime(2026, 5, 1)), -7);
      // Times of day must not change the result.
      expect(
        daysBetween(DateTime(2026, 5, 1, 23, 59), DateTime(2026, 5, 2, 0, 1)),
        1,
      );
    });

    test('daysBetween is stable across a DST change', () {
      // 2026-03-08 is a US spring-forward date; the host timezone may differ,
      // but a calendar-day difference must be exactly the number of days.
      expect(daysBetween(DateTime(2026, 3, 7), DateTime(2026, 3, 9)), 2);
      expect(daysBetween(DateTime(2026, 10, 24), DateTime(2026, 11, 2)), 9);
    });

    test('startOfWeek is Monday', () {
      expect(startOfWeek(DateTime(2026, 6, 3)).weekday, DateTime.monday);
      expect(startOfWeek(DateTime(2026, 6, 1)), DateTime(2026, 6, 1));
      expect(startOfWeek(DateTime(2026, 6, 7)), DateTime(2026, 6, 1));
    });
  });

  group('day keys', () {
    test('round-trip', () {
      final d = DateTime(2027, 11, 28);
      expect(dayKey(d), '2027-11-28');
      expect(tryParseDayKey('2027-11-28'), d);
    });

    test('rejects malformed or impossible input', () {
      expect(tryParseDayKey(null), isNull);
      expect(tryParseDayKey(''), isNull);
      expect(tryParseDayKey('28/11/2027'), isNull);
      expect(tryParseDayKey('2027-13-01'), isNull);
      expect(tryParseDayKey('2027-02-30'), isNull);
    });
  });

  group('splitSecondsByDay', () {
    test('session inside one day goes to that day', () {
      final r = splitSecondsByDay(
        start: DateTime(2026, 5, 1, 10),
        end: DateTime(2026, 5, 1, 11),
        durationSeconds: 3600,
      );
      expect(r, {DateTime(2026, 5, 1): 3600});
    });

    test('a session over midnight is split by wall-clock overlap', () {
      final r = splitSecondsByDay(
        start: DateTime(2026, 5, 1, 23, 30),
        end: DateTime(2026, 5, 2, 0, 30),
        durationSeconds: 3600,
      );
      expect(r[DateTime(2026, 5, 1)], 1800);
      expect(r[DateTime(2026, 5, 2)], 1800);
    });

    test('the parts always sum to the duration', () {
      final r = splitSecondsByDay(
        start: DateTime(2026, 5, 1, 23, 59, 7),
        end: DateTime(2026, 5, 3, 0, 0, 41),
        durationSeconds: 5413,
      );
      expect(r.values.fold<int>(0, (a, b) => a + b), 5413);
    });

    test('zero duration yields nothing; end before start is kept on start day',
        () {
      expect(
        splitSecondsByDay(
          start: DateTime(2026, 5, 1, 10),
          end: DateTime(2026, 5, 1, 11),
          durationSeconds: 0,
        ),
        isEmpty,
      );
      final r = splitSecondsByDay(
        start: DateTime(2026, 5, 1, 10),
        end: DateTime(2026, 5, 1, 9),
        durationSeconds: 120,
      );
      expect(r, {DateTime(2026, 5, 1): 120});
    });
  });
}
