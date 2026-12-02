import 'package:flutter/foundation.dart';

import '../../core/time/day_utils.dart';

/// Days between reviews. After studying a topic the first revision is due the
/// next day; each successful revision moves to the next, longer interval.
/// After the last one the topic counts as completed.
const List<int> kRevisionIntervalsDays = [1, 3, 7, 14, 30];

/// Study and revision state of one topic. Pure data + date arithmetic (no
/// Flutter, no database), so it is unit-tested directly.
@immutable
class TopicProgress {
  const TopicProgress({
    required this.topicId,
    required this.step,
    required this.lastStudiedOn,
    required this.nextDueOn,
    required this.createdAt,
    required this.updatedAt,
  });

  final String topicId;

  /// Revisions completed so far, 0..[kRevisionIntervalsDays].length.
  final int step;

  /// The day the topic was last studied or revised.
  final DateTime lastStudiedOn;

  /// When the next revision is due; null once every revision is done.
  final DateTime? nextDueOn;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isCompleted => step >= kRevisionIntervalsDays.length;

  bool isDue(DateTime today) {
    final due = nextDueOn;
    return due != null && !due.isAfter(today);
  }

  /// First study (or "studied again"): restarts the schedule from [today].
  factory TopicProgress.studied(
    String topicId,
    DateTime today, {
    required DateTime now,
    DateTime? createdAt,
  }) {
    final day = dayOf(today);
    return TopicProgress(
      topicId: topicId,
      step: 0,
      lastStudiedOn: day,
      nextDueOn: addDays(day, kRevisionIntervalsDays.first),
      createdAt: createdAt ?? now,
      updatedAt: now,
    );
  }

  /// Result of doing a revision today. A good revision moves to the next
  /// interval; "needs more work" restarts the schedule from tomorrow.
  TopicProgress afterReview(
    DateTime today, {
    required bool good,
    required DateTime now,
  }) {
    final day = dayOf(today);
    if (!good) {
      return TopicProgress(
        topicId: topicId,
        step: 0,
        lastStudiedOn: day,
        nextDueOn: addDays(day, kRevisionIntervalsDays.first),
        createdAt: createdAt,
        updatedAt: now,
      );
    }
    final next = step + 1;
    return TopicProgress(
      topicId: topicId,
      step: next,
      lastStudiedOn: day,
      nextDueOn: next >= kRevisionIntervalsDays.length
          ? null
          : addDays(day, kRevisionIntervalsDays[next]),
      createdAt: createdAt,
      updatedAt: now,
    );
  }

  /// Same shape for the database row and the JSON backup. The topic id is the
  /// primary key, so importing the same backup twice never duplicates.
  Map<String, Object?> toMap() => {
        'id': topicId,
        'step': step,
        'last_studied': dayKey(lastStudiedOn),
        'next_due': nextDueOn == null ? null : dayKey(nextDueOn!),
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  /// Throws [FormatException] when the row is not valid progress.
  factory TopicProgress.fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final step = m['step'];
    final last = tryParseDayKey(m['last_studied'] as String?);
    final rawDue = m['next_due'];
    final due = rawDue == null ? null : tryParseDayKey(rawDue as String?);
    if (id is! String || id.isEmpty) {
      throw const FormatException('topic: missing id');
    }
    if (step is! int || step < 0 || step > kRevisionIntervalsDays.length) {
      throw const FormatException('topic: bad step');
    }
    if (last == null) throw const FormatException('topic: bad last_studied');
    if (rawDue != null && due == null) {
      throw const FormatException('topic: bad next_due');
    }
    final created = m['created_at'];
    final updated = m['updated_at'];
    final now = DateTime.now().millisecondsSinceEpoch;
    return TopicProgress(
      topicId: id,
      step: step,
      lastStudiedOn: last,
      // A finished topic never has a due date, whatever the file says.
      nextDueOn: step >= kRevisionIntervalsDays.length ? null : due,
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(created is int ? created : now),
      updatedAt:
          DateTime.fromMillisecondsSinceEpoch(updated is int ? updated : now),
    );
  }
}
