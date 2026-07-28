import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/daily_goal.dart';
import '../data/repositories/goals_repository.dart';

final goalsProvider = FutureProvider<List<DailyGoal>>((ref) async {
  return GoalsRepository().getGoals();
});

final totalGoalsCountProvider = Provider<int>((ref) {
  final goals = ref.watch(goalsProvider).valueOrNull ?? [];

  return goals.length;
});

final completedGoalsCountProvider = Provider<int>((ref) {
  final goals = ref.watch(goalsProvider).valueOrNull ?? [];

  return goals.where((goal) => goal.completed).length;
});
