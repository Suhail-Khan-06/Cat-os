import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../stats/stats_provider.dart';
import '../timer/timer_provider.dart';
import 'settings_provider.dart';

/// Keeps the scheduled daily reminders consistent with the settings and with
/// today's progress. Re-plans whenever one of its inputs changes (reminder
/// on/off, time, exam date, daily target, whether today's target is reached,
/// or the calendar day), and at every app start.
///
/// Watched once from the app root; has no value of its own.
final reminderSyncProvider = Provider<void>((ref) {
  ref.watch(todayProvider); // re-plan the 14-day window every new day
  final enabled = ref.watch(settingsProvider.select((s) => s.reminderEnabled));
  final minute =
      ref.watch(settingsProvider.select((s) => s.reminderMinuteOfDay));
  final exam = ref.watch(settingsProvider.select((s) => s.examDate));
  final target = ref.watch(settingsProvider.select((s) => s.dailyTargetSeconds));
  final reached = ref.watch(statsProvider
      .select((a) => (a.valueOrNull?.todaySeconds ?? 0) >= target));

  unawaited(ref.read(notificationServiceProvider).scheduleStudyReminders(
        enabled: enabled,
        minuteOfDay: minute,
        examDate: exam,
        todayTargetReached: reached,
      ));
});
