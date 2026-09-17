import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/daily_goal.dart';
import '../data/repositories/goals_repository.dart';

// ─── Goals Notifier ───────────────────────────────────────────────────────────
//
// ROOT CAUSE OF ALL ADD/DELETE BUGS:
// The old code used FutureProvider + ref.invalidate(). That combination means:
//   1. ref.invalidate() marks the provider stale but does NOT immediately push
//      a new value to listeners — it only re-fetches when a listener rebuilds.
//   2. Meanwhile the UI is still showing the OLD list because no rebuild was
//      triggered yet.
//   3. When the re-fetch finally happens (next frame), the provider briefly
//      enters AsyncLoading, which the `when()` call can hide or flash.
//
// Fix: Use AsyncNotifier so we can:
//   • Apply optimistic in-memory updates INSTANTLY (add appends it right away).
//   • Persist to Isar in the background.
//   • No flicker, no stale state, no dependency on invalidate timing.
//
// Goals are a permanent record once logged: there is deliberately no
// deleteGoal() here any more. Toggling complete/incomplete is the only
// mutation a goal instance ever gets.

class GoalsNotifier extends AsyncNotifier<List<DailyGoal>> {
  @override
  Future<List<DailyGoal>> build() async {
    // Build a fresh repository using this notifier's own ref so there is
    // no dependency on goalsRepositoryProvider (avoids the old circular-
    // invalidate bug).
    return GoalsRepository(ref).getGoals();
  }

  Future<void> addGoal(String title, {bool recurring = false}) async {
    // 1. Optimistic update — append a temporary goal so the UI reflects the
    //    change instantly, before the DB write even starts.
    final tempGoal = DailyGoal()
      ..title = title
      ..completed = false
      ..createdAt = DateTime.now();

    final current = state.valueOrNull ?? [];
    state = AsyncData([...current, tempGoal]);

    // 2. Persist to DB (this also handles the recurring-titles store).
    await GoalsRepository(ref).addGoal(title, recurring: recurring);

    // 3. Refresh from DB so the real auto-increment id replaces the temp one.
    state = AsyncData(await GoalsRepository(ref).getGoals());

    // Also refresh the weekly strip and the full history view.
    ref.invalidate(weeklyGoalsProvider);
    ref.invalidate(goalHistoryProvider);
  }

  Future<void> toggleGoal(int id) async {
    // Optimistic toggle.
    final current = state.valueOrNull ?? [];
    state = AsyncData(current.map((g) {
      if (g.id == id) {
        return (DailyGoal()
          ..id = g.id
          ..title = g.title
          ..completed = !g.completed
          ..createdAt = g.createdAt);
      }
      return g;
    }).toList());

    await GoalsRepository(ref).toggleGoal(id);

    // Re-sync from DB to make sure completed state matches persisted value.
    state = AsyncData(await GoalsRepository(ref).getGoals());
    ref.invalidate(weeklyGoalsProvider);
    ref.invalidate(goalHistoryProvider);
  }
}

final goalsProvider =
    AsyncNotifierProvider<GoalsNotifier, List<DailyGoal>>(GoalsNotifier.new);

// ─── Derived providers ────────────────────────────────────────────────────────

final totalGoalsCountProvider = Provider<int>((ref) {
  final goals = ref.watch(goalsProvider).valueOrNull ?? [];
  return goals.length;
});

final completedGoalsCountProvider = Provider<int>((ref) {
  final goals = ref.watch(goalsProvider).valueOrNull ?? [];
  return goals.where((goal) => goal.completed).length;
});

// ─── Weekly strip ─────────────────────────────────────────────────────────────

final weeklyGoalsProvider =
    FutureProvider<List<MapEntry<DateTime, (int completed, int total)>>>(
        (ref) async {
  final goals =
      await ref.read(goalsRepositoryProvider).getGoalsForLastDays(7);

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  final results = <MapEntry<DateTime, (int, int)>>[];

  for (int i = 6; i >= 0; i--) {
    final day = today.subtract(Duration(days: i));
    final dayEnd = day.add(const Duration(days: 1));

    final dayGoals = goals.where(
      (g) => !g.createdAt.isBefore(day) && g.createdAt.isBefore(dayEnd),
    );

    results.add(MapEntry(day, (dayGoals.where((g) => g.completed).length,
        dayGoals.length)));
  }

  return results;
});

// ─── Full goal history ─────────────────────────────────────────────────────────
// New feature: "where do my goals save?" -- a permanent, browsable record of
// every day's goals, plus a goal-completion streak distinct from the study
// streak (consecutive days where every logged goal was completed).

class GoalDaySummary {
  final DateTime day;
  final List<DailyGoal> goals;
  const GoalDaySummary({required this.day, required this.goals});

  int get completedCount => goals.where((g) => g.completed).length;
  int get totalCount => goals.length;
  bool get allCompleted => goals.isNotEmpty && completedCount == totalCount;
}

class GoalHistory {
  // Newest day first.
  final List<GoalDaySummary> days;
  final int completionStreak;
  final double allTimeCompletionRate; // 0.0–1.0

  const GoalHistory({
    required this.days,
    required this.completionStreak,
    required this.allTimeCompletionRate,
  });
}

final goalHistoryProvider = FutureProvider<GoalHistory>((ref) async {
  final allGoals = await ref.read(goalsRepositoryProvider).getAllGoals();

  if (allGoals.isEmpty) {
    return const GoalHistory(days: [], completionStreak: 0, allTimeCompletionRate: 0);
  }

  final byDay = <DateTime, List<DailyGoal>>{};
  for (final goal in allGoals) {
    final day = DateTime(goal.createdAt.year, goal.createdAt.month, goal.createdAt.day);
    byDay.putIfAbsent(day, () => []).add(goal);
  }

  final sortedDays = byDay.keys.toList()..sort((a, b) => b.compareTo(a)); // newest first
  final summaries = sortedDays
      .map((day) => GoalDaySummary(day: day, goals: byDay[day]!))
      .toList();

  // Completion streak: consecutive days (starting from today or yesterday,
  // same "give today a pass until it ends" logic as the study streak) where
  // every goal logged that day was completed.
  final now = DateTime.now();
  var cursor = DateTime(now.year, now.month, now.day);

  final byDayLookup = {for (final s in summaries) s.day: s};

  // If today has no goals yet, or isn't fully done yet, start counting from
  // yesterday instead -- same forgiveness the study streak gives today.
  if (!(byDayLookup[cursor]?.allCompleted ?? false)) {
    cursor = cursor.subtract(const Duration(days: 1));
  }

  int streak = 0;
  while (byDayLookup[cursor]?.allCompleted ?? false) {
    streak++;
    cursor = cursor.subtract(const Duration(days: 1));
  }

  final totalCompleted = allGoals.where((g) => g.completed).length;
  final completionRate = allGoals.isEmpty ? 0.0 : totalCompleted / allGoals.length;

  return GoalHistory(
    days: summaries,
    completionStreak: streak,
    allTimeCompletionRate: completionRate,
  );
});
