import 'package:cat_os/main.dart';
import 'package:isar/isar.dart';

import '../models/daily_goal.dart';

class GoalsRepository {
  Future<void> addGoal(String title) async {
    final goal = DailyGoal()
      ..title = title
      ..completed = false
      ..createdAt = DateTime.now();

    await isar.writeTxn(() async {
      await isar.dailyGoals.put(goal);
    });
  }

  // Issue 10: Ensures it only fetches today's goals
  Future<List<DailyGoal>> getGoals() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final endOfDay = startOfDay.add(const Duration(days: 1));

    return await isar.dailyGoals
        .where()
        .filter()
        .createdAtBetween(startOfDay, endOfDay)
        .findAll();
  }

  Future<void> toggleGoal(int id) async {
    await isar.writeTxn(() async {
      final goal = await isar.dailyGoals.get(id);

      if (goal == null) return;

      goal.completed = !goal.completed;

      await isar.dailyGoals.put(goal);
    });
  }

  Future<void> deleteGoal(int id) async {
    await isar.writeTxn(() async {
      await isar.dailyGoals.delete(id);
    });
  }
}
