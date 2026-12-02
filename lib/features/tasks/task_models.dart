import 'package:flutter/foundation.dart';

import '../../core/time/day_utils.dart';

@immutable
class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.day,
    required this.done,
    this.recurringId,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;

  /// Local calendar day this task belongs to.
  final DateTime day;
  final bool done;
  final String? recurringId;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'day': dayKey(day),
        'done': done ? 1 : 0,
        'recurring_id': recurringId,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory TaskItem.fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final title = m['title'];
    final day = tryParseDayKey(m['day'] as String?);
    if (id is! String || id.isEmpty) {
      throw const FormatException('task: missing id');
    }
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('task: missing title');
    }
    if (day == null) throw const FormatException('task: bad day');
    final created = m['created_at'];
    final updated = m['updated_at'];
    final now = DateTime.now().millisecondsSinceEpoch;
    return TaskItem(
      id: id,
      title: title.trim(),
      day: day,
      done: m['done'] == 1 || m['done'] == true,
      recurringId: m['recurring_id'] as String?,
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(created is int ? created : now),
      updatedAt:
          DateTime.fromMillisecondsSinceEpoch(updated is int ? updated : now),
    );
  }

  TaskItem copyWith({bool? done}) => TaskItem(
        id: id,
        title: title,
        day: day,
        done: done ?? this.done,
        recurringId: recurringId,
        createdAt: createdAt,
        updatedAt: DateTime.now(),
      );
}

@immutable
class RecurringTask {
  const RecurringTask({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final DateTime createdAt;
  final DateTime updatedAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'title': title,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory RecurringTask.fromMap(Map<String, Object?> m) {
    final id = m['id'];
    final title = m['title'];
    if (id is! String || id.isEmpty) {
      throw const FormatException('recurring: missing id');
    }
    if (title is! String || title.trim().isEmpty) {
      throw const FormatException('recurring: missing title');
    }
    final created = m['created_at'];
    final updated = m['updated_at'];
    final now = DateTime.now().millisecondsSinceEpoch;
    return RecurringTask(
      id: id,
      title: title.trim(),
      createdAt:
          DateTime.fromMillisecondsSinceEpoch(created is int ? created : now),
      updatedAt:
          DateTime.fromMillisecondsSinceEpoch(updated is int ? updated : now),
    );
  }
}

/// Completion summary for one past day.
@immutable
class DayTaskSummary {
  const DayTaskSummary(this.day, this.done, this.total);
  final DateTime day;
  final int done;
  final int total;
}
