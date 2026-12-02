import '../../core/constants.dart';
import '../../core/time/day_utils.dart';
import '../sessions/session_record.dart';

/// Everything the dashboard, analytics and reminders need, derived in ONE
/// place from the list of sessions. Pure Dart (no Flutter / database), so the
/// day-boundary, streak and midnight-splitting rules are unit-tested.
///
/// Rules:
///  * A session that spans midnight contributes to each day it touches,
///    proportionally to wall-clock overlap ([splitSecondsByDay]).
///  * A day counts for the streak once it has at least [streakMinSeconds].
///  * The streak is not broken until the day is over: if today has not
///    reached the threshold yet, the streak is counted up to yesterday.
class StudyStats {
  StudyStats._(
    this._secondsByDay,
    this._subjectsByDay, {
    required this.today,
    required this.currentStreak,
    required this.bestStreak,
    required this.totalSeconds,
    required this.sessionCount,
    required this.todaySessionCount,
  });

  final DateTime today;
  final int currentStreak;
  final int bestStreak;
  final int totalSeconds;
  final int sessionCount;
  final int todaySessionCount;

  final Map<DateTime, int> _secondsByDay;
  final Map<DateTime, Map<CatSubject, int>> _subjectsByDay;

  factory StudyStats.compute(
    List<SessionRecord> sessions,
    DateTime now, {
    int streakMinSeconds = kStreakMinSeconds,
  }) {
    final today = dayOf(now);
    final byDay = <DateTime, int>{};
    final bySubject = <DateTime, Map<CatSubject, int>>{};
    var total = 0;
    var todayCount = 0;

    for (final s in sessions) {
      final parts = splitSecondsByDay(
        start: s.startedAt,
        end: s.endedAt,
        durationSeconds: s.durationSeconds,
      );
      parts.forEach((day, secs) {
        byDay[day] = (byDay[day] ?? 0) + secs;
        final m = bySubject.putIfAbsent(day, () => {});
        m[s.subject] = (m[s.subject] ?? 0) + secs;
      });
      total += s.durationSeconds;
      if (parts.containsKey(today)) todayCount++;
    }

    final qualifying = byDay.entries
        .where((e) => e.value >= streakMinSeconds)
        .map((e) => e.key)
        .toSet();

    // Current streak: walk back from today (or yesterday if today has not
    // qualified yet).
    var cursor = today;
    if (!qualifying.contains(cursor)) cursor = addDays(cursor, -1);
    var current = 0;
    while (qualifying.contains(cursor)) {
      current++;
      cursor = addDays(cursor, -1);
    }

    // Best streak: longest run of consecutive qualifying days.
    final sorted = qualifying.toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? prev;
    for (final d in sorted) {
      if (prev != null && daysBetween(prev, d) == 1) {
        run++;
      } else {
        run = 1;
      }
      if (run > best) best = run;
      prev = d;
    }

    return StudyStats._(
      byDay,
      bySubject,
      today: today,
      currentStreak: current,
      bestStreak: best,
      totalSeconds: total,
      sessionCount: sessions.length,
      todaySessionCount: todayCount,
    );
  }

  int secondsOn(DateTime day) => _secondsByDay[dayOf(day)] ?? 0;

  int get todaySeconds => secondsOn(today);

  /// Seconds per day for the last [n] days, oldest first, ending today.
  List<int> lastDays(int n) =>
      [for (var i = n - 1; i >= 0; i--) secondsOn(addDays(today, -i))];

  /// Seconds per Monday-based week for the last [weeks] weeks, oldest first.
  List<int> lastWeeks(int weeks) {
    final thisWeek = startOfWeek(today);
    final result = <int>[];
    for (var w = weeks - 1; w >= 0; w--) {
      final start = addDays(thisWeek, -7 * w);
      var sum = 0;
      for (var i = 0; i < 7; i++) {
        sum += secondsOn(addDays(start, i));
      }
      result.add(sum);
    }
    return result;
  }

  /// Seconds per section over the last [days] days (including today).
  Map<CatSubject, int> subjectSeconds(int days) {
    final result = {for (final s in CatSubject.values) s: 0};
    for (var i = 0; i < days; i++) {
      final m = _subjectsByDay[addDays(today, -i)];
      if (m == null) continue;
      m.forEach((s, v) => result[s] = result[s]! + v);
    }
    return result;
  }

  int secondsInLast(int days) =>
      lastDays(days).fold<int>(0, (a, b) => a + b);

  int daysStudiedInLast(int days) =>
      lastDays(days).where((s) => s > 0).length;

  /// Days with any recorded focus, newest first, for the heatmap.
  Map<DateTime, int> get secondsByDay => Map.unmodifiable(_secondsByDay);

  /// The scored section with the least time in the last [days] days, once
  /// there is enough history to say anything (at least 3 saved sessions).
  /// Returns null when there is no useful signal.
  CatSubject? mostNeglectedSection({int days = 7}) {
    if (sessionCount < 3) return null;
    final totals = subjectSeconds(days);
    CatSubject? least;
    for (final s in CatSubject.sections) {
      if (least == null || totals[s]! < totals[least]!) least = s;
    }
    return least;
  }
}
