import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// New feature (Section 3): the streakFreezesPerMonth constant existed but
/// had no UI or logic behind it. This tracks which calendar days have been
/// "frozen" this month, so a missed day doesn't break the streak.
class StreakFreezeState {
  final Set<DateTime> frozenDays;

  const StreakFreezeState({required this.frozenDays});

  int usedThisMonth(DateTime now) {
    return frozenDays
        .where((d) => d.year == now.year && d.month == now.month)
        .length;
  }

  int remainingThisMonth(DateTime now) {
    return (AppConstants.streakFreezesPerMonth - usedThisMonth(now))
        .clamp(0, AppConstants.streakFreezesPerMonth);
  }

  bool isFrozen(DateTime day) {
    final normalized = DateTime(day.year, day.month, day.day);
    return frozenDays.contains(normalized);
  }
}

class StreakFreezeNotifier extends StateNotifier<StreakFreezeState> {
  static const _key = 'streak_frozen_days';

  StreakFreezeNotifier() : super(const StreakFreezeState(frozenDays: {})) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final days = raw.map((s) => DateTime.parse(s)).toSet();
    state = StreakFreezeState(frozenDays: days);
  }

  /// Freezes today, if a freeze is still available this month. Returns
  /// whether the freeze was applied.
  Future<bool> freezeToday() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (state.isFrozen(today)) return true;
    if (state.remainingThisMonth(now) <= 0) return false;

    final updated = {...state.frozenDays, today};
    state = StreakFreezeState(frozenDays: updated);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      updated.map((d) => d.toIso8601String()).toList(),
    );

    return true;
  }
}

final streakFreezeProvider =
    StateNotifierProvider<StreakFreezeNotifier, StreakFreezeState>(
  (ref) => StreakFreezeNotifier(),
);
