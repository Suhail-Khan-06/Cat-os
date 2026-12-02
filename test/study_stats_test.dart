import 'package:cat_os/core/constants.dart';
import 'package:cat_os/features/sessions/session_record.dart';
import 'package:cat_os/features/stats/study_stats.dart';
import 'package:flutter_test/flutter_test.dart';

SessionRecord session(
  String id,
  DateTime start,
  int seconds, {
  CatSubject subject = CatSubject.qa,
}) {
  return SessionRecord(
    id: id,
    subject: subject,
    startedAt: start,
    endedAt: start.add(Duration(seconds: seconds)),
    durationSeconds: seconds,
    createdAt: start,
    updatedAt: start,
  );
}

void main() {
  final now = DateTime(2026, 6, 10, 12);

  test('empty history', () {
    final s = StudyStats.compute(const [], now);
    expect(s.currentStreak, 0);
    expect(s.bestStreak, 0);
    expect(s.totalSeconds, 0);
    expect(s.todaySeconds, 0);
    expect(s.mostNeglectedSection(), isNull);
  });

  test('streak counts consecutive days that reach the minimum', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 900),
      session('b', DateTime(2026, 6, 9, 9), 900),
      session('c', DateTime(2026, 6, 8, 9), 900),
    ], now);
    expect(s.currentStreak, 3);
    expect(s.bestStreak, 3);
  });

  test('today not yet studied keeps the streak alive from yesterday', () {
    final s = StudyStats.compute([
      session('b', DateTime(2026, 6, 9, 9), 900),
      session('c', DateTime(2026, 6, 8, 9), 900),
    ], now);
    expect(s.currentStreak, 2);
  });

  test('a missed day breaks the current streak but not the best streak', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 900),
      // 9 June missed
      session('c', DateTime(2026, 6, 8, 9), 900),
      session('d', DateTime(2026, 6, 7, 9), 900),
      session('e', DateTime(2026, 6, 6, 9), 900),
    ], now);
    expect(s.currentStreak, 1);
    expect(s.bestStreak, 3);
  });

  test('a day under the minimum does not count', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), kStreakMinSeconds - 1),
    ], now);
    expect(s.currentStreak, 0);
  });

  test('several short sessions in a day add up to qualify', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 300),
      session('b', DateTime(2026, 6, 10, 15), 300),
    ], now);
    expect(s.currentStreak, 1);
    expect(s.todaySessionCount, 2);
  });

  test('a session over midnight credits both days', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 9, 23, 30), 3600),
    ], now);
    expect(s.secondsOn(DateTime(2026, 6, 9)), 1800);
    expect(s.secondsOn(DateTime(2026, 6, 10)), 1800);
    expect(s.totalSeconds, 3600);
  });

  test('lastDays is oldest-first and ends today', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 600),
      session('b', DateTime(2026, 6, 8, 9), 1200),
    ], now);
    expect(s.lastDays(3), [1200, 0, 600]);
  });

  test('subjectSeconds and most neglected section', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 3600, subject: CatSubject.qa),
      session('b', DateTime(2026, 6, 9, 9), 1800, subject: CatSubject.varc),
      session('c', DateTime(2026, 6, 8, 9), 600, subject: CatSubject.qa),
    ], now);
    final totals = s.subjectSeconds(7);
    expect(totals[CatSubject.qa], 4200);
    expect(totals[CatSubject.varc], 1800);
    expect(totals[CatSubject.dilr], 0);
    expect(s.mostNeglectedSection(), CatSubject.dilr);
  });

  test('no neglected-section claim with fewer than 3 sessions', () {
    final s = StudyStats.compute([
      session('a', DateTime(2026, 6, 10, 9), 3600),
    ], now);
    expect(s.mostNeglectedSection(), isNull);
  });
}
