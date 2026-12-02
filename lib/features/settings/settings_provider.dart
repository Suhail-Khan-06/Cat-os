import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants.dart';
import '../../core/providers.dart';
import '../../core/time/day_utils.dart';
import 'app_settings.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  static const _kName = 'settings.name';
  static const _kTarget = 'settings.daily_target_min';
  static const _kExam = 'settings.exam_day';
  static const _kReminderOn = 'settings.reminder_on';
  static const _kReminderAt = 'settings.reminder_minute';
  static const _kTheme = 'settings.theme_mode';
  static const _kOnboarded = 'settings.onboarded';

  /// Sync bookkeeping for the three synced settings (name, daily target, exam
  /// date) and the onboarded flag: when they last changed on this device, and
  /// whether that change has been uploaded yet.
  static const kUpdatedAt = 'settings.updated_at';
  static const kDirty = 'settings.dirty';

  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  AppSettings build() {
    final p = ref.read(prefsProvider);
    final target = (p.getInt(_kTarget) ?? kDefaultDailyTargetMinutes)
        .clamp(kMinDailyTargetMinutes, kMaxDailyTargetMinutes)
        .toInt();
    final reminderAt =
        (p.getInt(_kReminderAt) ?? 19 * 60).clamp(0, 24 * 60 - 1).toInt();
    return AppSettings(
      name: p.getString(_kName) ?? '',
      dailyTargetMinutes: target,
      examDate: tryParseDayKey(p.getString(_kExam)),
      reminderEnabled: p.getBool(_kReminderOn) ?? false,
      reminderMinuteOfDay: reminderAt,
      themeMode: _themeFrom(p.getString(_kTheme)),
      onboardingDone: p.getBool(_kOnboarded) ?? false,
    );
  }

  static ThemeMode _themeFrom(String? v) {
    switch (v) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> _touch() async {
    await _prefs.setInt(kUpdatedAt, DateTime.now().millisecondsSinceEpoch);
    await _prefs.setBool(kDirty, true);
  }

  Future<void> setName(String name) async {
    final trimmed = name.trim();
    state = state.copyWith(name: trimmed);
    await _prefs.setString(_kName, trimmed);
    await _touch();
  }

  Future<void> setDailyTargetMinutes(int minutes) async {
    final v = minutes.clamp(kMinDailyTargetMinutes, kMaxDailyTargetMinutes).toInt();
    state = state.copyWith(dailyTargetMinutes: v);
    await _prefs.setInt(_kTarget, v);
    await _touch();
  }

  Future<void> setExamDate(DateTime? date) async {
    if (date == null) {
      state = state.copyWith(clearExamDate: true);
      await _prefs.remove(_kExam);
    } else {
      final d = dayOf(date);
      state = state.copyWith(examDate: d);
      await _prefs.setString(_kExam, dayKey(d));
    }
    await _touch();
  }

  Future<void> setReminder({required bool enabled, int? minuteOfDay}) async {
    state = state.copyWith(
      reminderEnabled: enabled,
      reminderMinuteOfDay: minuteOfDay,
    );
    await _prefs.setBool(_kReminderOn, enabled);
    if (minuteOfDay != null) await _prefs.setInt(_kReminderAt, minuteOfDay);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    await _prefs.setString(_kTheme, mode.name);
  }

  Future<void> completeOnboarding() async {
    state = state.copyWith(onboardingDone: true);
    await _prefs.setBool(_kOnboarded, true);
    await _touch();
  }

  /// Applies settings that arrived from the cloud. Does not mark them dirty:
  /// they are already there. Values are validated; anything malformed is
  /// ignored rather than trusted.
  Future<void> applyRemote(Map<String, Object?> payload, int updatedAtMs) async {
    final name = payload['name'];
    final target = payload['dailyTargetMinutes'];
    final exam = payload['examDay'];

    var next = state;
    if (name is String) {
      final trimmed = name.trim();
      next = next.copyWith(name: trimmed.length > 60 ? trimmed.substring(0, 60) : trimmed);
      await _prefs.setString(_kName, next.name);
    }
    if (target is int) {
      final v = target.clamp(kMinDailyTargetMinutes, kMaxDailyTargetMinutes).toInt();
      next = next.copyWith(dailyTargetMinutes: v);
      await _prefs.setInt(_kTarget, v);
    }
    if (payload.containsKey('examDay')) {
      final d = exam is String ? tryParseDayKey(exam) : null;
      if (d == null) {
        next = next.copyWith(clearExamDate: true);
        await _prefs.remove(_kExam);
      } else {
        next = next.copyWith(examDate: d);
        await _prefs.setString(_kExam, dayKey(d));
      }
    }
    if (payload['onboarded'] == true && !next.onboardingDone) {
      next = next.copyWith(onboardingDone: true);
      await _prefs.setBool(_kOnboarded, true);
    }
    await _prefs.setInt(kUpdatedAt, updatedAtMs);
    await _prefs.setBool(kDirty, false);
    state = next;
  }

  /// Clears every preference key this app owns. With [keepDevicePrefs] (an
  /// account change), what belongs to the phone rather than to the account
  /// stays: finished onboarding, theme and the reminder.
  Future<void> resetAll({bool keepDevicePrefs = false}) async {
    final old = state;
    await _prefs.clear();
    if (!keepDevicePrefs) {
      state = const AppSettings();
      return;
    }
    // One state change, so onboarding never flashes up in between.
    state = AppSettings(
      onboardingDone: old.onboardingDone,
      themeMode: old.themeMode,
      reminderEnabled: old.reminderEnabled,
      reminderMinuteOfDay: old.reminderMinuteOfDay,
    );
    await _prefs.setBool(_kOnboarded, old.onboardingDone);
    await _prefs.setString(_kTheme, old.themeMode.name);
    await _prefs.setBool(_kReminderOn, old.reminderEnabled);
    await _prefs.setInt(_kReminderAt, old.reminderMinuteOfDay);
  }
}
