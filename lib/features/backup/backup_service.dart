import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/providers.dart';
import '../../core/time/day_utils.dart';
import '../mocks/mock_repository.dart';
import '../mocks/mocks_provider.dart';
import '../sessions/session_repository.dart';
import '../sessions/sessions_provider.dart';
import '../settings/settings_provider.dart';
import '../syllabus/topic_provider.dart';
import '../syllabus/topic_repository.dart';
import '../tasks/task_repository.dart';
import '../tasks/tasks_provider.dart';
import 'backup_codec.dart';

class ImportSummary {
  const ImportSummary({
    required this.added,
    required this.updated,
    required this.unchanged,
    required this.skipped,
  });

  final int added;
  final int updated;
  final int unchanged;
  final int skipped;
}

/// Export / import of all user data as one JSON file.
///
/// Import is a merge, never a wipe: records are matched by id, a record is
/// only overwritten when the file's copy is newer, and everything is written
/// in a single transaction. Importing the same file twice changes nothing.
class BackupService {
  BackupService(this._ref);
  final Ref _ref;

  Database get _db => _ref.read(databaseProvider);

  Future<File> writeExportFile() async {
    final sessions = await _ref.read(sessionRepositoryProvider).all();
    final mocks = await _ref.read(mockRepositoryProvider).all();
    final taskRepo = _ref.read(taskRepositoryProvider);
    final tasks = await taskRepo.all();
    final recurring = await taskRepo.recurring();
    final topics = (await _ref.read(topicRepositoryProvider).all()).values.toList();
    final settings = _ref.read(settingsProvider);

    final json = BackupCodec.encode(BackupData(
      sessions: sessions,
      tasks: tasks,
      recurring: recurring,
      mocks: mocks,
      topicProgress: topics,
      settings: {
        'name': settings.name,
        'dailyTargetMinutes': settings.dailyTargetMinutes,
        'examDay': settings.examDate == null ? null : dayKey(settings.examDate!),
      },
    ));

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/cat-os-backup-${dayKey(DateTime.now())}.json');
    return file.writeAsString(json, flush: true);
  }

  /// Validates the whole file first, then merges it in one transaction.
  Future<ImportSummary> importJson(String json) async {
    final parsed = BackupCodec.decode(json);
    final data = parsed.data;
    var added = 0;
    var updated = 0;
    var unchanged = 0;

    await _db.transaction((txn) async {
      Future<void> merge(
        String table,
        String id,
        int updatedAtMs,
        Map<String, Object?> row,
      ) async {
        final existing = await txn.query(table,
            columns: ['updated_at'], where: 'id = ?', whereArgs: [id], limit: 1);
        if (existing.isEmpty) {
          // Restoring a missing record is a new change. With its old date, an
          // earlier synced deletion would remove it again.
          await txn.insert(table,
              {...row, 'updated_at': DateTime.now().millisecondsSinceEpoch});
          added++;
        } else {
          final current = existing.first['updated_at'] as int? ?? 0;
          if (updatedAtMs > current) {
            await txn.insert(table, row,
                conflictAlgorithm: ConflictAlgorithm.replace);
            updated++;
          } else {
            unchanged++;
          }
        }
      }

      for (final s in data.sessions) {
        await merge(SessionRepository.table, s.id,
            s.updatedAt.millisecondsSinceEpoch, s.toMap());
      }
      for (final r in data.recurring) {
        await merge(TaskRepository.recurringTable, r.id,
            r.updatedAt.millisecondsSinceEpoch, r.toMap());
      }
      for (final t in data.tasks) {
        // A repeating task instance may already exist for that day under a
        // different id (generated locally). The unique index would reject the
        // insert, so treat that as unchanged instead of failing the import.
        if (t.recurringId != null) {
          final dup = await txn.query(TaskRepository.tasksTable,
              columns: ['id'],
              where: 'recurring_id = ? AND day = ? AND id != ?',
              whereArgs: [t.recurringId, dayKey(t.day), t.id],
              limit: 1);
          if (dup.isNotEmpty) {
            unchanged++;
            continue;
          }
        }
        await merge(TaskRepository.tasksTable, t.id,
            t.updatedAt.millisecondsSinceEpoch, t.toMap());
      }
      for (final m in data.mocks) {
        await merge(MockRepository.table, m.id,
            m.updatedAt.millisecondsSinceEpoch, m.toMap());
      }
      for (final t in data.topicProgress) {
        await merge(TopicRepository.table, t.topicId,
            t.updatedAt.millisecondsSinceEpoch, t.toMap());
      }
    });

    // Settings are only filled in when the user has not set them yet, so an
    // import can never silently overwrite their current exam date or target.
    final s = data.settings;
    final current = _ref.read(settingsProvider);
    final notifier = _ref.read(settingsProvider.notifier);
    if (current.name.isEmpty && s['name'] is String) {
      await notifier.setName(s['name']! as String);
    }
    if (current.examDate == null) {
      final exam = tryParseDayKey(s['examDay'] as String?);
      if (exam != null) await notifier.setExamDate(exam);
    }

    await _ref.read(sessionsProvider.notifier).reload();
    await _ref.read(mocksProvider.notifier).reload();
    await _ref.read(tasksProvider.notifier).reload();
    await _ref.read(topicProgressProvider.notifier).reload();

    return ImportSummary(
      added: added,
      updated: updated,
      unchanged: unchanged,
      skipped: parsed.skipped,
    );
  }
}

final backupServiceProvider = Provider<BackupService>((ref) => BackupService(ref));
