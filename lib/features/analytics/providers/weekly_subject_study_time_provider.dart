import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/providers/session_provider.dart';

final weeklySubjectStudyTimeProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final sessions = await ref.watch(
    allSessionsProvider.future,
  );

  final now = DateTime.now();

  final today = DateTime(
    now.year,
    now.month,
    now.day,
  );

  final startOfWeek = today.subtract(
    Duration(days: today.weekday - 1),
  );

  final endOfWeek = startOfWeek.add(
    const Duration(days: 7),
  );

  final result = <String, int>{};

  for (final session in sessions) {
    if (!session.startedAt.isBefore(startOfWeek) &&
        session.startedAt.isBefore(endOfWeek)) {
      result.update(
        session.subject,
        (value) => value + session.durationSeconds,
        ifAbsent: () => session.durationSeconds,
      );
    }
  }

  return result;
});
