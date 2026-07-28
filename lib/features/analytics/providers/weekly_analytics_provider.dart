import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/providers/session_provider.dart';

final weeklyStudyProvider = FutureProvider<List<int>>((ref) async {
  final sessions = await ref.watch(
    allSessionsProvider.future,
  );

  final result = List.filled(7, 0);

  final now = DateTime.now();

  final today = DateTime(
    now.year,
    now.month,
    now.day,
  );

  final startOfWeek = today.subtract(
    Duration(days: today.weekday - 1),
  );

  for (final session in sessions) {
    final sessionDay = DateTime(
      session.startedAt.year,
      session.startedAt.month,
      session.startedAt.day,
    );

    final difference = sessionDay
        .difference(
          startOfWeek,
        )
        .inDays;

    if (difference >= 0 && difference < 7) {
      result[difference] += session.durationSeconds;
    }
  }

  return result;
});
