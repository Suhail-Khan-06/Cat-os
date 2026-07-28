import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/providers/session_provider.dart';
import 'analytics_period_provider.dart';

final analyticsStudyProvider = FutureProvider<List<int>>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  final period = ref.watch(analyticsPeriodProvider);

  if (period == AnalyticsPeriod.allTime) {
    final result = List.filled(1, 0);

    for (final session in sessions) {
      result[0] += session.durationSeconds;
    }

    return result;
  }

  final days = period == AnalyticsPeriod.week ? 7 : 30;

  final result = List.filled(days, 0);

  final now = DateTime.now();

  final today = DateTime(
    now.year,
    now.month,
    now.day,
  );

  final startDate = today.subtract(Duration(days: days - 1));

  for (final session in sessions) {
    final sessionDay = DateTime(
      session.startedAt.year,
      session.startedAt.month,
      session.startedAt.day,
    );

    final difference = sessionDay.difference(startDate).inDays;

    if (difference >= 0 && difference < days) {
      result[difference] += session.durationSeconds;
    }
  }

  return result;
});
