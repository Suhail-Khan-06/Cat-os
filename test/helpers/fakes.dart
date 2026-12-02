import 'package:cat_os/core/ids.dart';
import 'package:cat_os/core/time/day_utils.dart';
import 'package:cat_os/features/mocks/mock_repository.dart';
import 'package:cat_os/features/mocks/mock_test.dart';
import 'package:cat_os/features/sessions/session_record.dart';
import 'package:cat_os/features/sessions/session_repository.dart';
import 'package:cat_os/features/syllabus/topic_progress.dart';
import 'package:cat_os/features/syllabus/topic_repository.dart';
import 'package:cat_os/features/tasks/task_models.dart';
import 'package:cat_os/features/tasks/task_repository.dart';

/// In-memory stand-ins for the SQLite repositories, so widget tests can run
/// the real providers and screens without a database.
class FakeSessionRepository implements SessionRepository {
  final List<SessionRecord> rows = [];

  @override
  Future<List<SessionRecord>> all() async =>
      [...rows]..sort((a, b) => b.startedAt.compareTo(a.startedAt));

  @override
  Future<void> upsert(SessionRecord s) async {
    rows.removeWhere((r) => r.id == s.id);
    rows.add(s);
  }

  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r.id == id);

  @override
  Future<DateTime?> updatedAtOf(String id) async {
    for (final r in rows) {
      if (r.id == id) return r.updatedAt;
    }
    return null;
  }
}

class FakeMockRepository implements MockRepository {
  final List<MockTest> rows = [];

  @override
  Future<List<MockTest>> all() async => [...rows]
    ..sort((a, b) {
      final c = b.takenOn.compareTo(a.takenOn);
      return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
    });

  @override
  Future<void> upsert(MockTest m) async {
    rows.removeWhere((r) => r.id == m.id);
    rows.add(m);
  }

  @override
  Future<void> delete(String id) async => rows.removeWhere((r) => r.id == id);
}

class FakeTaskRepository implements TaskRepository {
  final List<TaskItem> tasks = [];
  final List<RecurringTask> templates = [];

  @override
  Future<List<TaskItem>> tasksOn(DateTime day) async => [
        for (final t in tasks)
          if (isSameDay(t.day, day)) t
      ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  @override
  Future<List<TaskItem>> all() async => [...tasks];

  @override
  Future<List<RecurringTask>> recurring() async => [...templates];

  @override
  Future<List<DayTaskSummary>> recentSummaries(DateTime today, int days) async {
    final from = addDays(today, -days);
    final byDay = <DateTime, List<TaskItem>>{};
    for (final t in tasks) {
      if (!t.day.isBefore(from) && t.day.isBefore(today)) {
        byDay.putIfAbsent(t.day, () => []).add(t);
      }
    }
    final sortedDays = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final d in sortedDays)
        DayTaskSummary(
            d, byDay[d]!.where((t) => t.done).length, byDay[d]!.length),
    ];
  }

  @override
  Future<void> insert(TaskItem t) async {
    if (tasks.any((x) => x.id == t.id)) return;
    tasks.add(t);
  }

  @override
  Future<void> setDone(String id, bool done) async {
    final i = tasks.indexWhere((t) => t.id == id);
    if (i < 0) return;
    final t = tasks[i];
    tasks[i] = TaskItem(
      id: t.id,
      title: t.title,
      day: t.day,
      done: done,
      recurringId: t.recurringId,
      createdAt: t.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> delete(String id) async => tasks.removeWhere((t) => t.id == id);

  @override
  Future<void> restore(TaskItem t) async {
    tasks.removeWhere((x) => x.id == t.id);
    tasks.add(t);
  }

  @override
  Future<void> addRecurring(String title, DateTime today) async {
    final now = DateTime.now();
    final template = RecurringTask(
        id: newId(), title: title, createdAt: now, updatedAt: now);
    templates.add(template);
    tasks.add(TaskItem(
      id: newId(),
      title: title,
      day: today,
      done: false,
      recurringId: template.id,
      createdAt: now,
      updatedAt: now,
    ));
  }

  @override
  Future<void> deleteRecurring(String id) async =>
      templates.removeWhere((t) => t.id == id);

  @override
  Future<void> ensureRecurringFor(DateTime today) async {}
}

class FakeTopicRepository implements TopicRepository {
  final Map<String, TopicProgress> rows = {};

  @override
  Future<Map<String, TopicProgress>> all() async => {...rows};

  @override
  Future<void> upsert(TopicProgress p) async => rows[p.topicId] = p;

  @override
  Future<void> delete(String topicId) async => rows.remove(topicId);
}
