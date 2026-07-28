import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/data/models/study_session.dart';
import '../../timer/data/repositories/session_repository.dart';
import '../../timer/providers/session_provider.dart';

// ─── Base Data Provider for Today ─────────────────────────────────────────────
final todaySessionsProvider = FutureProvider<List<StudySession>>((ref) async {
  return SessionRepository().getTodaySessions();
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

final streakProvider = FutureProvider<int>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  if (sessions.isEmpty) return 0;

  final studiedDays = <DateTime>{};

  for (final session in sessions) {
    final day = DateTime(
      session.startedAt.year,
      session.startedAt.month,
      session.startedAt.day,
    );

    studiedDays.add(day);
  }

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
