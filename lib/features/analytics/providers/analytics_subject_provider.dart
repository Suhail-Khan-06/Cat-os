import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/providers/session_provider.dart';
import 'analytics_period_provider.dart';

final analyticsSubjectStudyProvider =
    FutureProvider<Map<String, int>>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  final period = ref.watch(analyticsPeriodProvider);

  DateTime? startDate;

  if (period == AnalyticsPeriod.week) {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    startDate = today.subtract(
      const Duration(days: 6),
    );
  }

  if (period == AnalyticsPeriod.month) {
    final now = DateTime.now();

    final today = DateTime(
      now.year,
      now.month,
      now.day,
    );

    startDate = today.subtract(
      const Duration(days: 29),
    );
  }

  final result = <String, int>{};

  for (final session in sessions) {
    if (startDate != null && session.startedAt.isBefore(startDate)) {
      continue;
    }

    result.update(
      session.subject,
      (value) => value + session.durationSeconds,
      ifAbsent: () => session.durationSeconds,
    );
  }

  return result;
});
