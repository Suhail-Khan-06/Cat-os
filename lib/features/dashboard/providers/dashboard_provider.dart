import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/data/models/study_session.dart';
import '../../timer/providers/session_provider.dart';
import '../../../core/services/streak_freeze_provider.dart';

// ─── Base Data Provider for Today ─────────────────────────────────────────────
// Bug fix: this used to run its own separate Isar query
// (SessionRepository().getTodaySessions()) completely independent of
// allSessionsProvider. Editing or deleting a session in Study History only
// ever invalidated allSessionsProvider -- so the History list updated
// correctly, but the Dashboard's "Today's Study" total and session count
// (both derived from this provider) silently kept showing the old numbers,
// since nothing told this separate query to refetch. Deriving from
// allSessionsProvider instead means any invalidation of it automatically
// cascades here too, and removes a second, driftable definition of "today".
final todaySessionsProvider = FutureProvider<List<StudySession>>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);
  final now = DateTime.now();
  final startOfDay = DateTime(now.year, now.month, now.day);
  final endOfDay = startOfDay.add(const Duration(days: 1));

  return sessions
      .where((s) =>
          !s.startedAt.isBefore(startOfDay) && s.startedAt.isBefore(endOfDay))
      .toList();
});

// ─── Derived Metric Providers ─────────────────────────────────────────────────

final todayStudySecondsProvider = FutureProvider<int>((ref) async {
  final sessions = await ref.watch(todaySessionsProvider.future);

  // The ?? [] acts as a safety net for the null-safety compiler
  return sessions.fold<int>(
    0,
    (sum, s) => sum + s.durationSeconds,
  );
});

final todaySessionCountProvider = FutureProvider<int>((ref) async {
  final sessions = await ref.watch(todaySessionsProvider.future);
  //print('TODAY COUNT = ${sessions.length}');
  return sessions.length;
});

final totalStudyHoursProvider = FutureProvider<double>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  final totalSeconds = sessions.fold<int>(
    0,
    (sum, s) => sum + s.durationSeconds,
  );

  return totalSeconds / 3600;
});

// "Perfect time to push": the hour (0-23) this person most commonly starts
// a session, computed from the last 14 days of history. Shared between the
// notification scheduler (shell_screen.dart) and the Notifications settings
// screen, which now shows this back to the user instead of it being an
// invisible backend tweak. Returns null when there isn't enough history
// yet to say anything meaningful.
final preferredStudyHourProvider = FutureProvider<int?>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);
  final cutoff = DateTime.now().subtract(const Duration(days: 14));
  final recentHours = sessions
      .where((s) => s.startedAt.isAfter(cutoff))
      .map((s) => s.startedAt.hour)
      .toList();

  if (recentHours.length < 4) return null;

  final counts = <int, int>{};
  for (final hour in recentHours) {
    counts[hour] = (counts[hour] ?? 0) + 1;
  }

  return counts.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
});

// "Smarter push" -- which weekdays this person has actually shown any
// study activity on, over the last 4 weeks. Used to skip scheduling a
// reminder on a day they reliably never study (e.g. Sundays), rather than
// nagging uselessly regardless of day. Returns null when there's not
// enough history yet to make that call safely -- in that case every day
// stays eligible, same as before this existed.
final activeWeekdaysProvider = FutureProvider<Set<int>?>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);
  final cutoff = DateTime.now().subtract(const Duration(days: 28));
  final recent = sessions.where((s) => s.startedAt.isAfter(cutoff)).toList();

  // Need at least a couple of weeks of signal before trusting a pattern.
  if (recent.length < 6) return null;

  return recent.map((s) => s.startedAt.weekday).toSet();
});

final streakProvider = FutureProvider<int>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);
  // New feature: a frozen day counts the same as a studied day for streak
  // purposes, so a streak freeze actually protects the streak.
  final freezeState = ref.watch(streakFreezeProvider);

  if (sessions.isEmpty && freezeState.frozenDays.isEmpty) return 0;

  final studiedDays = <DateTime>{};

  for (final session in sessions) {
    final day = DateTime(
      session.startedAt.year,
      session.startedAt.month,
      session.startedAt.day,
    );

    studiedDays.add(day);
  }

  studiedDays.addAll(freezeState.frozenDays);

  var currentDay = DateTime.now();

  currentDay = DateTime(
    currentDay.year,
    currentDay.month,
    currentDay.day,
  );

  if (!studiedDays.contains(currentDay)) {
    currentDay = currentDay.subtract(
      const Duration(days: 1),
    );
  }

  int streak = 0;

  while (studiedDays.contains(currentDay)) {
    streak++;

    currentDay = currentDay.subtract(
      const Duration(days: 1),
    );
  }

  return streak;
});
