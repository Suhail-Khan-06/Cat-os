import 'package:cat_os/core/constants.dart';
import 'package:cat_os/core/time/day_utils.dart';
import 'package:cat_os/features/syllabus/syllabus_catalog.dart';
import 'package:cat_os/features/syllabus/topic_progress.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2027, 3, 10);
  final now = DateTime(2027, 3, 10, 9);

  TopicProgress studied() =>
      TopicProgress.studied('qa.percentages', today, now: now);

  group('schedule', () {
    test('studying a topic schedules the first revision for tomorrow', () {
      final p = studied();
      expect(p.step, 0);
      expect(p.lastStudiedOn, today);
      expect(p.nextDueOn, DateTime(2027, 3, 11));
      expect(p.isCompleted, isFalse);
      expect(p.isDue(today), isFalse);
      expect(p.isDue(DateTime(2027, 3, 11)), isTrue);
    });

    test('a topic stays due while overdue', () {
      expect(studied().isDue(DateTime(2027, 3, 20)), isTrue);
    });

    test('good revisions follow 1, 3, 7, 14, 30 days then complete', () {
      var p = studied();
      var day = today;
      final gaps = <int>[];
      for (var i = 0; i < kRevisionIntervalsDays.length; i++) {
        day = p.nextDueOn!;
        p = p.afterReview(day, good: true, now: now);
        gaps.add(p.nextDueOn == null ? -1 : daysBetween(day, p.nextDueOn!));
      }
      // Gaps after each revision: 3, 7, 14, 30, then completed (-1).
      expect(gaps, [3, 7, 14, 30, -1]);
      expect(p.isCompleted, isTrue);
      expect(p.nextDueOn, isNull);
      expect(p.isDue(DateTime(2030, 1, 1)), isFalse);
    });

    test('"needs more work" restarts the schedule from tomorrow', () {
      var p = studied();
      p = p.afterReview(DateTime(2027, 3, 11), good: true, now: now); // step 1
      p = p.afterReview(DateTime(2027, 3, 14), good: true, now: now); // step 2
      expect(p.step, 2);
      p = p.afterReview(DateTime(2027, 3, 21), good: false, now: now);
      expect(p.step, 0);
      expect(p.nextDueOn, DateTime(2027, 3, 22));
    });

    test('reviewing late counts from the day it was actually done', () {
      final p = studied().afterReview(DateTime(2027, 3, 20), good: true, now: now);
      expect(p.lastStudiedOn, DateTime(2027, 3, 20));
      expect(p.nextDueOn, DateTime(2027, 3, 23));
    });

    test('studying again restarts but keeps the original creation time', () {
      final created = DateTime(2027, 1, 1);
      final p = TopicProgress.studied('qa.percentages', today,
          now: now, createdAt: created);
      expect(p.createdAt, created);
      expect(p.updatedAt, now);
    });

    test('schedule arithmetic is DST-safe across a month boundary', () {
      final p = TopicProgress.studied('x', DateTime(2027, 3, 31), now: now);
      expect(p.nextDueOn, DateTime(2027, 4, 1));
    });
  });

  group('persistence', () {
    test('round-trips through toMap / fromMap', () {
      final p = studied().afterReview(DateTime(2027, 3, 11), good: true, now: now);
      final back = TopicProgress.fromMap(p.toMap());
      expect(back.topicId, p.topicId);
      expect(back.step, 1);
      expect(back.lastStudiedOn, p.lastStudiedOn);
      expect(back.nextDueOn, p.nextDueOn);
    });

    test('a completed topic keeps no due date even if a file says otherwise',
        () {
      final map = studied().toMap()
        ..['step'] = kRevisionIntervalsDays.length
        ..['next_due'] = '2027-04-01';
      expect(TopicProgress.fromMap(map).nextDueOn, isNull);
    });

    test('rejects invalid rows', () {
      Map<String, Object?> good() => studied().toMap();
      expect(() => TopicProgress.fromMap(good()..['id'] = ''),
          throwsFormatException);
      expect(() => TopicProgress.fromMap(good()..['step'] = -1),
          throwsFormatException);
      expect(() => TopicProgress.fromMap(good()..['step'] = 99),
          throwsFormatException);
      expect(() => TopicProgress.fromMap(good()..['step'] = 'two'),
          throwsFormatException);
      expect(() => TopicProgress.fromMap(good()..['last_studied'] = 'soon'),
          throwsFormatException);
      expect(() => TopicProgress.fromMap(good()..['next_due'] = '2027-02-30'),
          throwsFormatException);
    });
  });

  group('catalog', () {
    test('ids are unique, non-empty and prefixed by their section', () {
      final ids = <String>{};
      for (final t in kSyllabus) {
        expect(t.id, isNotEmpty);
        expect(ids.add(t.id), isTrue, reason: 'duplicate id ${t.id}');
        expect(t.id.startsWith('${t.section.id}.'), isTrue, reason: t.id);
        expect(t.name.trim(), isNotEmpty);
      }
    });

    test('every scored section has topics, and General has none', () {
      for (final s in CatSubject.sections) {
        expect(topicsFor(s), isNotEmpty);
      }
      expect(topicsFor(CatSubject.general), isEmpty);
    });

    test('lookup by id', () {
      expect(kSyllabusById['qa.percentages']?.name, 'Percentages');
      expect(kSyllabusById['nope'], isNull);
    });
  });
}
