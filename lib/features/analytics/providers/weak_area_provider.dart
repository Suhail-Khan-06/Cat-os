import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../mocks/data/mock_test_repository.dart';
import '../../timer/providers/session_provider.dart';

/// New feature: the single highest-leverage suggestion left, per the app
/// review -- it connects two things the app already tracks (mock sectional
/// scores, per-subject session time) that previously never talked to each
/// other, into one prescriptive line instead of two silent data silos.
class WeakAreaSuggestion {
  final String subject;
  final String message;
  final bool isActionable; // true = lowest score AND least time this week

  const WeakAreaSuggestion({
    required this.subject,
    required this.message,
    required this.isActionable,
  });
}

const _sectionSubjects = ['QA', 'VARC', 'DILR'];

final weakAreaSuggestionProvider =
    FutureProvider<WeakAreaSuggestion?>((ref) async {
  final mocks = await ref.watch(mockTestsProvider.future);
  if (mocks.isEmpty) return null;

  // mockTestsProvider is sorted newest-first; average the last 3 to smooth
  // out one bad/good mock rather than reacting to a single data point.
  final recentMocks = mocks.take(3).toList();

  final avgScores = <String, double>{
    'QA': recentMocks.map((m) => m.qaScore).reduce((a, b) => a + b) /
        recentMocks.length,
    'VARC': recentMocks.map((m) => m.varcScore).reduce((a, b) => a + b) /
        recentMocks.length,
    'DILR': recentMocks.map((m) => m.dilrScore).reduce((a, b) => a + b) /
        recentMocks.length,
  };

  // All-zero sectional data (mocks logged with only an overall score) --
  // nothing meaningful to compare, so don't manufacture a false signal.
  if (avgScores.values.every((v) => v == 0)) return null;

  final weakestSubject =
      avgScores.entries.reduce((a, b) => a.value < b.value ? a : b).key;

  // Time spent per section over the last 7 days.
  final sessions = await ref.watch(allSessionsProvider.future);
  final weekAgo = DateTime.now().subtract(const Duration(days: 7));

  final timeMap = {for (final s in _sectionSubjects) s: 0};
  for (final session in sessions) {
    if (session.startedAt.isAfter(weekAgo) &&
        timeMap.containsKey(session.subject)) {
      timeMap[session.subject] =
          timeMap[session.subject]! + session.durationSeconds;
    }
  }

  final leastTimeSubject =
      timeMap.entries.reduce((a, b) => a.value < b.value ? a : b).key;

  final weakestMinutes = timeMap[weakestSubject]! ~/ 60;

  if (weakestSubject == leastTimeSubject) {
    // The actionable case: weakest section is also the most neglected one.
    return WeakAreaSuggestion(
      subject: weakestSubject,
      message: weakestMinutes == 0
          ? '$weakestSubject is your lowest-scoring section and hasn\'t '
              'had a session this week. Log 30 min today.'
          : '$weakestSubject is your lowest-scoring section and gets the '
              'least time (${weakestMinutes}m this week). Worth a session.',
      isActionable: true,
    );
  }

  // Softer nudge: still worth surfacing, but it's not being neglected --
  // just genuinely the weakest section on paper.
  return WeakAreaSuggestion(
    subject: weakestSubject,
    message: '$weakestSubject is your lowest-scoring section across '
        'recent mocks — worth extra reps when you can.',
    isActionable: false,
  );
});
