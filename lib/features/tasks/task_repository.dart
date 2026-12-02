import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/ids.dart';
import '../../core/providers.dart';
import '../../core/time/day_utils.dart';
import 'task_models.dart';

/// Id of the instance of repeating task [recurringId] on [day]. Derived, not
/// random, so two devices that each create today's instance produce the same
/// record (one cloud document) instead of two copies.
String recurringInstanceId(String recurringId, DateTime day) =>
    '$recurringId:${dayKey(day)}';

class TaskRepository {
  TaskRepository(this._db, this._prefs);
  final Database _db;
  final SharedPreferences _prefs;

  static const tasksTable = 'tasks';
  static const recurringTable = 'recurring_tasks';
  static const _kGeneratedFor = 'tasks.recurring_generated_for';

  Future<List<TaskItem>> tasksOn(DateTime day) async {
    final rows = await _db.query(
      tasksTable,
      where: 'day = ?',
      whereArgs: [dayKey(day)],
      orderBy: 'created_at ASC',
    );
    return _parseTasks(rows);
  }

  /// Every task ever recorded (used by backup export).
  Future<List<TaskItem>> all() async {
    final rows = await _db.query(tasksTable, orderBy: 'day ASC, created_at ASC');
    return _parseTasks(rows);
  }

  Future<List<RecurringTask>> recurring() async {
    final rows = await _db.query(recurringTable, orderBy: 'created_at ASC');
    final result = <RecurringTask>[];
    for (final r in rows) {
      try {
        result.add(RecurringTask.fromMap(r));
      } on FormatException {
        continue;
      }
    }
    return result;
  }

  /// Completion per day for the [days] days *before* [today], newest first,
  /// skipping days that had no tasks.
  Future<List<DayTaskSummary>> recentSummaries(DateTime today, int days) async {
    final from = addDays(today, -days);
    final rows = await _db.rawQuery(
      'SELECT day, COUNT(*) AS total, SUM(done) AS done FROM tasks '
      'WHERE day >= ? AND day < ? GROUP BY day ORDER BY day DESC',
      [dayKey(from), dayKey(today)],
    );
    final result = <DayTaskSummary>[];
    for (final r in rows) {
      final day = tryParseDayKey(r['day'] as String?);
      if (day == null) continue;
      result.add(DayTaskSummary(
          day, (r['done'] as int?) ?? 0, (r['total'] as int?) ?? 0));
    }
    return result;
  }

  Future<void> insert(TaskItem t) => _db.insert(
        tasksTable,
        t.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  Future<void> setDone(String id, bool done) => _db.update(
        tasksTable,
        {
          'done': done ? 1 : 0,
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );

  Future<void> delete(String id) =>
      _db.delete(tasksTable, where: 'id = ?', whereArgs: [id]);

  Future<void> restore(TaskItem t) => _db.insert(
        tasksTable,
        t.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  /// Creates a repeating task and, in the same transaction, today's instance.
  Future<void> addRecurring(String title, DateTime today) async {
    final now = DateTime.now();
    final template = RecurringTask(
        id: newId(), title: title, createdAt: now, updatedAt: now);
    await _db.transaction((txn) async {
      await txn.insert(recurringTable, template.toMap());
      await txn.insert(
        tasksTable,
        TaskItem(
          id: recurringInstanceId(template.id, today),
          title: title,
          day: today,
          done: false,
          recurringId: template.id,
          createdAt: now,
          updatedAt: now,
        ).toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    });
  }

  /// Stops a task from repeating. Already-created days are left untouched.
  Future<void> deleteRecurring(String id) =>
      _db.delete(recurringTable, where: 'id = ?', whereArgs: [id]);

  /// Creates today's instance of every repeating task, at most once per day.
  ///
  /// The "generated for" marker means deleting today's instance of a repeating
  /// task really removes it for today (it is not silently re-created on the
  /// next refresh); the unique index on (recurring_id, day) guarantees no
  /// duplicates even if this ran twice.
  Future<void> ensureRecurringFor(DateTime today) async {
    final key = dayKey(today);
    if (_prefs.getString(_kGeneratedFor) == key) return;
    final templates = await recurring();
    final now = DateTime.now();
    await _db.transaction((txn) async {
      for (final t in templates) {
        await txn.insert(
          tasksTable,
          TaskItem(
            id: recurringInstanceId(t.id, today),
            title: t.title,
            day: today,
            done: false,
            recurringId: t.id,
            createdAt: now,
            // Generated, not edited: dated at the start of the day so a deletion
            // or tick made on another phone today always wins over it.
            updatedAt: dayOf(today),
          ).toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
    });
    await _prefs.setString(_kGeneratedFor, key);
  }

  List<TaskItem> _parseTasks(List<Map<String, Object?>> rows) {
    final result = <TaskItem>[];
    for (final r in rows) {
      try {
        result.add(TaskItem.fromMap(r));
      } on FormatException {
        continue;
      }
    }
    return result;
  }
}

final taskRepositoryProvider = Provider<TaskRepository>(
  (ref) => TaskRepository(ref.watch(databaseProvider), ref.watch(prefsProvider)),
);
