import 'package:cat_os/main.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/daily_goal.dart';

// NOTE: GoalsRepository no longer imports or touches goalsProvider / weeklyGoalsProvider.
// All provider invalidation is now handled by GoalsNotifier itself (in goals_provider.dart).
// This breaks the old circular-dependency: repository → invalidate provider →
// provider depends on repository → circular error.
//
// Goals are a permanent record once created: there is deliberately no
// deleteGoal() here. Once you log a goal for a day, that record -- whether
// you ended up completing it or not -- stays. Stopping a *recurring* goal
// from reappearing tomorrow (removeRecurringTitle, below) is a separate,
// forward-only action that never touches any day's already-created record.

class GoalsRepository {
  final Ref ref;
  GoalsRepository(this.ref);

  static const _recurringTitlesKey = 'recurring_goal_titles';

  Future<void> addGoal(String title, {bool recurring = false}) async {
    final goal = DailyGoal()
      ..title = title
      ..completed = false
      ..createdAt = DateTime.now();

    await isar.writeTxn(() async {
      await isar.dailyGoals.put(goal);
    });

    if (recurring) {
      await _addRecurringTitle(title);
    }
  }

  Future<List<DailyGoal>> getGoals() async {
    await _ensureRecurringGoalsForToday();

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return isar.dailyGoals
        .where()
        .filter()
        .createdAtBetween(startOfDay, endOfDay)
        .findAll();
  }

  Future<List<DailyGoal>> getGoalsForLastDays(int days) async {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final rangeStart = startOfToday.subtract(Duration(days: days - 1));
    final rangeEnd = startOfToday.add(const Duration(days: 1));

    return isar.dailyGoals
        .where()
        .filter()
        .createdAtBetween(rangeStart, rangeEnd)
        .findAll();
  }

  /// Every goal ever logged, oldest first. Backs the full Goal History view
  /// -- since goals can no longer be deleted, this is a genuine permanent
  /// record, not just a recent window.
  Future<List<DailyGoal>> getAllGoals() async {
    return isar.dailyGoals.where().sortByCreatedAt().findAll();
  }

  Future<void> toggleGoal(int id) async {
    await isar.writeTxn(() async {
      final goal = await isar.dailyGoals.get(id);
      if (goal == null) return;
      goal.completed = !goal.completed;
      await isar.dailyGoals.put(goal);
    });
  }

  // ── Recurring goals ───────────────────────────────────────────────────────

  Future<void> _addRecurringTitle(String title) async {
    final prefs = await SharedPreferences.getInstance();
    final titles = prefs.getStringList(_recurringTitlesKey) ?? [];
    if (!titles.contains(title)) {
      titles.add(title);
      await prefs.setStringList(_recurringTitlesKey, titles);
    }
  }

  Future<List<String>> getRecurringTitles() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_recurringTitlesKey) ?? [];
  }

  /// Stops a recurring goal from being recreated on future days. Does NOT
  /// touch any goal instance that's already been logged -- past and
  /// today's records for this title are untouched and permanent.
  Future<void> removeRecurringTitle(String title) async {
    final prefs = await SharedPreferences.getInstance();
    final titles = prefs.getStringList(_recurringTitlesKey) ?? [];
    titles.remove(title);
    await prefs.setStringList(_recurringTitlesKey, titles);
  }

  Future<void> _ensureRecurringGoalsForToday() async {
    final recurringTitles = await getRecurringTitles();
    if (recurringTitles.isEmpty) return;

    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    final todaysGoals = await isar.dailyGoals
        .where()
        .filter()
        .createdAtBetween(startOfDay, endOfDay)
        .findAll();

    final todaysTitles = todaysGoals.map((g) => g.title).toSet();

    for (final title in recurringTitles) {
      if (!todaysTitles.contains(title)) {
        final goal = DailyGoal()
          ..title = title
          ..completed = false
          ..createdAt = DateTime.now();

        await isar.writeTxn(() async {
          await isar.dailyGoals.put(goal);
        });
      }
    }
  }
}

final goalsRepositoryProvider = Provider<GoalsRepository>((ref) {
  return GoalsRepository(ref);
});
