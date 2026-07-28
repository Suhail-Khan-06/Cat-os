import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../timer/providers/session_provider.dart';

final heatmapProvider = FutureProvider<Map<DateTime, int>>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  final result = <DateTime, int>{};
  // for (final session in sessions) {
  //   print(
  //     'SESSION: ${session.subject} ${session.startedAt}',
  //   );
  // }

  for (final session in sessions) {
    final day = DateTime(
      session.startedAt.year,
      session.startedAt.month,
      session.startedAt.day,
    );

    result.update(
      day,
      (value) => value + session.durationSeconds,
      ifAbsent: () => session.durationSeconds,
    );
  }
  //print(result);
  return result;
});
