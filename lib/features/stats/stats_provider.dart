import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../sessions/sessions_provider.dart';
import 'study_stats.dart';

/// Derived, recomputed only when the session list or the calendar day
/// changes (not on every frame, and not on unrelated state changes).
final statsProvider = Provider<AsyncValue<StudyStats>>((ref) {
  final today = ref.watch(todayProvider);
  final sessions = ref.watch(sessionsProvider);
  return sessions.whenData(
    // Noon of "today" keeps `now` unambiguous on the correct calendar day.
    (list) => StudyStats.compute(list, today.add(const Duration(hours: 12))),
  );
});
