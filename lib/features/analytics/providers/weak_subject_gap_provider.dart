import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../timer/providers/session_provider.dart';

/// How long it's been since a section was last studied, and which section
/// that is.
///
/// Deliberately independent of weakAreaSuggestionProvider (which needs
/// logged mock scores and returns nothing until at least one mock exists).
/// This only needs session history, so the coach's Phase 2 "you haven't
/// touched DILR in 4 days" callout can work from day one.
class WeakSubjectGap {
  final CatSubject subject;
  final int gapDays;
  final bool neverStudied;

  const WeakSubjectGap({
    required this.subject,
    required this.gapDays,
    required this.neverStudied,
  });
}

const _trackedSubjects = [
  CatSubject.quantitative,
  CatSubject.verbal,
  CatSubject.logical,
];

CatSubject? _matchSubject(String shortName) {
  for (final s in _trackedSubjects) {
    if (s.shortName == shortName) return s;
  }
  return null;
}

final weakSubjectGapProvider = FutureProvider<WeakSubjectGap?>((ref) async {
  final sessions = await ref.watch(allSessionsProvider.future);

  // Fewer than 3 logged sessions total: too early to call any one subject
  // "neglected" -- on day one, two of three sections have a gap of
  // "forever" just because the user hasn't gotten to them yet, and flagging
  // that reads as noise rather than a real pattern.
  if (sessions.length < 3) return null;

  final now = DateTime.now();
  final lastStudied = <CatSubject, DateTime>{};

  for (final session in sessions) {
    final subject = _matchSubject(session.subject);
    if (subject == null) continue;
    final existing = lastStudied[subject];
    if (existing == null || session.startedAt.isAfter(existing)) {
      lastStudied[subject] = session.startedAt;
    }
  }

  WeakSubjectGap? worst;
  for (final subject in _trackedSubjects) {
    final last = lastStudied[subject];
    final gapDays = last == null ? 9999 : now.difference(last).inDays;
    if (worst == null || gapDays > worst.gapDays) {
      worst = WeakSubjectGap(
        subject: subject,
        gapDays: gapDays,
        neverStudied: last == null,
      );
    }
  }
  return worst;
});
