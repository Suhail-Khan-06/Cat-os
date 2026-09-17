import 'dart:math';

import '../constants/app_constants.dart';
import '../constants/motivation_bank.dart';

/// Title + body for one scheduled accountability notification.
class NotificationCopy {
  final String title;
  final String body;
  const NotificationCopy(this.title, this.body);
}

/// Phase 2: every scheduled notification is built from what's actually true
/// for that specific moment -- the time slot it fires in, days left to CAT,
/// whether a section has gone untouched, today's progress, and streak
/// length -- instead of a shuffled line from a flat quote list with a
/// generic "Day X streak. Y min left" suffix bolted on.
///
/// Doesn't throw out the old quote bank: motivation_bank.dart's tiers
/// (brutalQuotes, gentleNudges, streakProtectors, morningFuel,
/// eveningAccountability, examCountdown, weekendWarrior) still supply the
/// hook line and variety across a day/week. This engine decides WHICH tier
/// fits the moment, then appends the deterministic rule-based context
/// (exam proximity, subject gap, exact progress, streak) that used to be
/// missing entirely.
class AccountabilityCopyEngine {
  const AccountabilityCopyEngine._();

  static final Random _random = Random();

  /// Returns null when `scheduledAt`'s hour falls outside 5am-11pm. Rule:
  /// never send after 11pm, and there's no defined slot before 5am either,
  /// so silence is correct there rather than guessing a phrasing that was
  /// never specified.
  static NotificationCopy? build({
    required DateTime scheduledAt,
    required DateTime examDate,
    required int currentSeconds,
    required int targetSeconds,
    required int streak,
    CatSubject? weakSubject,
    int? weakSubjectGapDays,
  }) {
    final hour = scheduledAt.hour;
    if (hour < 5 || hour >= 23) return null;

    final daysLeft = examDate.difference(scheduledAt).inDays;
    final progress =
        targetSeconds <= 0 ? 0.0 : currentSeconds / targetSeconds;

    final pool = _pickPool(
      progress: progress,
      streak: streak,
      daysLeft: daysLeft,
      scheduledAt: scheduledAt,
    );
    final quote = pool[_random.nextInt(pool.length)];

    var title = quote['title'] ?? '';
    // Rule: inside 60 days of the exam, every notification references the
    // exact day count, title included, not just buried in the body.
    if (daysLeft >= 0 && daysLeft < 60) {
      title = '$title · $daysLeft days left';
    }

    final body = StringBuffer(quote['body'] ?? '');
    body.write(_progressSuffix(currentSeconds, targetSeconds, streak));
    body.write(_subjectGapSuffix(weakSubject, weakSubjectGapDays));
    body.write(_daysToCatSuffix(daysLeft));

    return NotificationCopy(title, body.toString().trim());
  }

  static List<Map<String, String>> _pickPool({
    required double progress,
    required int streak,
    required int daysLeft,
    required DateTime scheduledAt,
  }) {
    final hour = scheduledAt.hour;
    final isWeekend = scheduledAt.weekday == DateTime.saturday ||
        scheduledAt.weekday == DateTime.sunday;

    // Inside a month of the exam, proximity dominates every other signal --
    // near-panic mode, every notification carries that weight.
    if (daysLeft >= 0 && daysLeft < 30) {
      return examCountdown;
    }

    // Long streak at risk: protect what's been built rather than just
    // threatening about the gap.
    if (streak >= 7 && progress < 1.0) {
      return streakProtectors;
    }

    if (progress <= 0.0) {
      if (isWeekend && hour < 12) return weekendWarrior;
      if (hour < 12) return morningFuel;
      if (hour >= 18) return eveningAccountability;
      return brutalQuotes;
    }

    if (progress < 1.0 && progress > 0.4) {
      return gentleNudges;
    }

    return brutalQuotes;
  }

  static String _progressSuffix(
    int currentSeconds,
    int targetSeconds,
    int streak,
  ) {
    final remainingMinutes = ((targetSeconds - currentSeconds) / 60).ceil();
    if (remainingMinutes <= 0) return '';

    final progress =
        targetSeconds <= 0 ? 0.0 : currentSeconds / targetSeconds;
    final streakPart = streak > 0 ? 'Day $streak streak. ' : '';

    if (progress >= 0.6) {
      return ' $streakPart$remainingMinutes min from done.';
    }
    return ' $streakPart$remainingMinutes min left for today\'s goal '
        '(as of last check).';
  }

  static String _subjectGapSuffix(CatSubject? subject, int? gapDays) {
    if (subject == null || gapDays == null || gapDays <= 3) return '';
    final name = subject.shortName;

    if (gapDays >= 9999) {
      return ' $name hasn\'t had a single session yet.';
    }
    if (gapDays > 5) {
      return ' $name is a section people lose CAT attempts over. '
          '$gapDays days untouched.';
    }
    return ' You haven\'t opened $name in $gapDays days. That\'s $gapDays '
        'days of someone else pulling ahead.';
  }

  static String _daysToCatSuffix(int daysLeft) {
    if (daysLeft < 0) return '';
    if (daysLeft < 30) return ' $daysLeft days to CAT. Every session counts now.';
    if (daysLeft < 60) return ' $daysLeft days to CAT.';
    if (daysLeft < 100) return ' Under 3 months to CAT ($daysLeft days).';
    if (daysLeft < 200) {
      return ' $daysLeft days to CAT — double digits soon.';
    }
    return ' $daysLeft days to CAT — still time, but it\'s moving.';
  }
}
