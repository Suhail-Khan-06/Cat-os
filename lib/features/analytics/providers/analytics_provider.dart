import 'package:cat_os/features/timer/providers/session_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final subjectStudyTimeProvider = FutureProvider<Map<String, int>>((ref) async {
  final sessions = await ref.watch(
    allSessionsProvider.future,
  );

  final result = <String, int>{};

  for (final session in sessions) {
    final duration = session.durationSeconds.toInt();

    result.update(
      session.subject,
      (value) => value + duration,
      ifAbsent: () => duration,
    );
  }

  return result;
});
