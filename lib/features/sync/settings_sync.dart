import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers.dart';
import '../../core/time/day_utils.dart';
import '../settings/settings_provider.dart';
import 'sync_models.dart';

/// Bridges the synced part of the settings to the sync engine.
class SettingsSync implements SettingsSyncPort {
  SettingsSync(this._ref);
  final Ref _ref;

  SharedPreferences get _prefs => _ref.read(prefsProvider);

  @override
  int get updatedAt => _prefs.getInt(SettingsNotifier.kUpdatedAt) ?? 0;

  @override
  bool get dirty => _prefs.getBool(SettingsNotifier.kDirty) ?? false;

  @override
  Map<String, Object?> toPayload() {
    final s = _ref.read(settingsProvider);
    return {
      'name': s.name,
      'dailyTargetMinutes': s.dailyTargetMinutes,
      'examDay': s.examDate == null ? null : dayKey(s.examDate!),
      'onboarded': s.onboardingDone,
    };
  }

  @override
  Future<void> markClean(int atUpdatedAt) async {
    if (updatedAt == atUpdatedAt) {
      await _prefs.setBool(SettingsNotifier.kDirty, false);
    }
  }

  @override
  Future<void> markDirty() => _prefs.setBool(SettingsNotifier.kDirty, true);

  @override
  Future<void> applyRemote(Map<String, Object?> payload, int updatedAt) =>
      _ref.read(settingsProvider.notifier).applyRemote(payload, updatedAt);

  /// Linking a device to an account: the account's own setup wins if it has
  /// one. This device's settings are marked as never changed (time 0), which
  /// anything in the cloud beats, so they are uploaded only when the cloud has
  /// none. A device that never finished setup uploads nothing.
  Future<void> prepareForLink() async {
    final done = _ref.read(settingsProvider).onboardingDone;
    await _prefs.setInt(SettingsNotifier.kUpdatedAt, 0);
    await _prefs.setBool(SettingsNotifier.kDirty, done);
  }
}
