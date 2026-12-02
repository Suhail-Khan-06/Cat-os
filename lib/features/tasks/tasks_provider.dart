import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import 'task_models.dart';
import 'task_repository.dart';

class TasksState {
  const TasksState({
    required this.today,
    required this.recurring,
    required this.recent,
  });

  final List<TaskItem> today;
  final List<RecurringTask> recurring;
  final List<DayTaskSummary> recent;

  int get doneCount => today.where((t) => t.done).length;
}

/// Today's tasks + repeating templates + the last week's completion.
/// Rebuilds automatically when the calendar day changes.
final tasksProvider =
    AsyncNotifierProvider<TasksNotifier, TasksState>(TasksNotifier.new);

class TasksNotifier extends AsyncNotifier<TasksState> {
  TaskRepository get _repo => ref.read(taskRepositoryProvider);

  @override
  Future<TasksState> build() async {
    final today = ref.watch(todayProvider);
    return _load(today);
  }

  Future<TasksState> _load(DateTime today) async {
    await _repo.ensureRecurringFor(today);
    final results = await Future.wait([
      _repo.tasksOn(today),
      _repo.recurring(),
      _repo.recentSummaries(today, 7),
    ]);
    return TasksState(
      today: results[0] as List<TaskItem>,
      recurring: results[1] as List<RecurringTask>,
      recent: results[2] as List<DayTaskSummary>,
    );
  }

  Future<void> _reload() async {
    state = AsyncData(await _load(ref.read(todayProvider)));
  }

  /// Returns false when [title] is blank.
  Future<bool> add(String title, {bool repeatDaily = false}) async {
    final clean = title.trim();
    if (clean.isEmpty) return false;
    final today = ref.read(todayProvider);
    if (repeatDaily) {
      await _repo.addRecurring(clean, today);
    } else {
      final now = DateTime.now();
      await _repo.insert(TaskItem(
        id: newId(),
        title: clean,
        day: today,
        done: false,
        createdAt: now,
        updatedAt: now,
      ));
    }
    await _reload();
    return true;
  }

  Future<void> toggle(TaskItem task) async {
    await _repo.setDone(task.id, !task.done);
    await _reload();
  }

  /// Removes the task from the visible list immediately (a swiped-away
  /// Dismissible must leave the tree in the same frame), then persists.
  Future<void> remove(TaskItem task) async {
    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(TasksState(
        today: [for (final t in current.today) if (t.id != task.id) t],
        recurring: current.recurring,
        recent: current.recent,
      ));
    }
    await _repo.delete(task.id);
    await _reload();
  }

  Future<void> undoRemove(TaskItem task) async {
    // Stamped as a new change, so a deletion that already synced loses to it.
    await _repo.restore(task.copyWith());
    await _reload();
  }

  Future<void> stopRepeating(RecurringTask t) async {
    await _repo.deleteRecurring(t.id);
    await _reload();
  }

  Future<void> reload() => _reload();
}
