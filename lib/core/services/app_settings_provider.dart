import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Single source of truth for user-editable app settings that used to be
/// hardcoded/inconsistent across screens (daily target, exam date).
class AppSettings {
  final int dailyTargetSeconds;
  final DateTime examDate;
  // Optional, user-supplied free-tier Gemini API key. Null/empty means the
  // AI mock debrief falls back to a fully local, zero-cost heuristic
  // generator instead -- this key is never required for the app to work.
  final String? geminiApiKey;

  const AppSettings({
    required this.dailyTargetSeconds,
    required this.examDate,
    this.geminiApiKey,
  });

  bool get hasGeminiKey => geminiApiKey != null && geminiApiKey!.isNotEmpty;

  AppSettings copyWith({
    int? dailyTargetSeconds,
    DateTime? examDate,
    String? geminiApiKey,
    bool clearGeminiKey = false,
  }) {
    return AppSettings(
      dailyTargetSeconds: dailyTargetSeconds ?? this.dailyTargetSeconds,
      examDate: examDate ?? this.examDate,
      geminiApiKey: clearGeminiKey ? null : (geminiApiKey ?? this.geminiApiKey),
    );
  }
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  static const _targetKey = 'settings_daily_target_seconds';
  static const _examDateKey = 'settings_exam_date_millis';
  static const _geminiKeyKey = 'settings_gemini_api_key';

  AppSettingsNotifier()
      : super(
          AppSettings(
            dailyTargetSeconds: AppConstants.defaultDailyTargetSeconds,
            examDate: AppConstants.defaultExamDate,
          ),
        ) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final target = prefs.getInt(_targetKey);
    final examMillis = prefs.getInt(_examDateKey);
    final geminiKey = prefs.getString(_geminiKeyKey);

    state = state.copyWith(
      dailyTargetSeconds: target,
      examDate: examMillis != null
          ? DateTime.fromMillisecondsSinceEpoch(examMillis)
          : null,
      geminiApiKey: geminiKey,
    );
  }

  Future<void> setDailyTargetHours(int hours) async {
    final seconds = hours * 3600;
    state = state.copyWith(dailyTargetSeconds: seconds);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_targetKey, seconds);
  }

  Future<void> setExamDate(DateTime date) async {
    state = state.copyWith(examDate: date);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_examDateKey, date.millisecondsSinceEpoch);
  }

  /// Entirely optional -- the app and the mock debrief both work without
  /// this ever being set.
  Future<void> setGeminiApiKey(String key) async {
    final trimmed = key.trim();
    state = state.copyWith(geminiApiKey: trimmed);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_geminiKeyKey, trimmed);
  }

  Future<void> clearGeminiApiKey() async {
    state = state.copyWith(clearGeminiKey: true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_geminiKeyKey);
  }
}

final appSettingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>(
  (ref) => AppSettingsNotifier(),
);
