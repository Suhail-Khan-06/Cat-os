import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/time/day_utils.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.name = '',
    this.dailyTargetMinutes = kDefaultDailyTargetMinutes,
    this.examDate,
    this.reminderEnabled = false,
    this.reminderMinuteOfDay = 19 * 60,
    this.themeMode = ThemeMode.system,
    this.onboardingDone = false,
  });

  final String name;
  final int dailyTargetMinutes;

  /// The user's own CAT date. Never hard-coded: null until the user sets it.
  final DateTime? examDate;
  final bool reminderEnabled;
  final int reminderMinuteOfDay;
  final ThemeMode themeMode;
  final bool onboardingDone;

  int get dailyTargetSeconds => dailyTargetMinutes * 60;

  /// Whole days from [today] to the exam; null when no date is set.
  /// 0 = exam day, negative = the date has passed.
  int? daysToExam(DateTime today) =>
      examDate == null ? null : daysBetween(today, examDate!);

  AppSettings copyWith({
    String? name,
    int? dailyTargetMinutes,
    DateTime? examDate,
    bool clearExamDate = false,
    bool? reminderEnabled,
    int? reminderMinuteOfDay,
    ThemeMode? themeMode,
    bool? onboardingDone,
  }) {
    return AppSettings(
      name: name ?? this.name,
      dailyTargetMinutes: dailyTargetMinutes ?? this.dailyTargetMinutes,
      examDate: clearExamDate ? null : (examDate ?? this.examDate),
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderMinuteOfDay: reminderMinuteOfDay ?? this.reminderMinuteOfDay,
      themeMode: themeMode ?? this.themeMode,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }
}
