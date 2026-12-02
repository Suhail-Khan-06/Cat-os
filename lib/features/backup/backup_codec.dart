import 'dart:convert';

import '../mocks/mock_test.dart';
import '../sessions/session_record.dart';
import '../syllabus/topic_progress.dart';
import '../tasks/task_models.dart';

const String kBackupFormat = 'cat-os-backup';
const int kBackupVersion = 1;

/// Everything stored in a backup file.
class BackupData {
  const BackupData({
    this.sessions = const [],
    this.tasks = const [],
    this.recurring = const [],
    this.mocks = const [],
    this.topicProgress = const [],
    this.settings = const {},
  });

  final List<SessionRecord> sessions;
  final List<TaskItem> tasks;
  final List<RecurringTask> recurring;
  final List<MockTest> mocks;

  /// Added in app 0.3.0. Optional in the file: older backups have none.
  final List<TopicProgress> topicProgress;
  final Map<String, Object?> settings;
}

class BackupParseResult {
  const BackupParseResult(this.data, this.skipped);
  final BackupData data;

  /// Rows that were present but invalid (corrupt or hand-edited) and ignored.
  final int skipped;
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Pure JSON <-> model conversion. Deliberately free of Flutter and database
/// code so it can be unit-tested, and so a bad file can never half-apply: the
/// whole file is parsed and validated before anything is written.
abstract class BackupCodec {
  static String encode(BackupData data, {DateTime? now}) {
    final map = <String, Object?>{
      'format': kBackupFormat,
      'version': kBackupVersion,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'settings': data.settings,
      'sessions': data.sessions.map((e) => e.toMap()).toList(),
      'tasks': data.tasks.map((e) => e.toMap()).toList(),
      'recurringTasks': data.recurring.map((e) => e.toMap()).toList(),
      'mockTests': data.mocks.map((e) => e.toMap()).toList(),
      'topicProgress': data.topicProgress.map((e) => e.toMap()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static BackupParseResult decode(String json) {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException {
      throw const BackupFormatException('This file is not valid JSON.');
    }
    if (root is! Map<String, dynamic>) {
      throw const BackupFormatException('This is not a CAT OS backup.');
    }
    // `root` is assigned inside the try block, so Dart does not keep its
    // promoted type inside closures. Bind the checked value to a new variable.
    final Map<String, dynamic> map = root;
    if (map['format'] != kBackupFormat) {
      throw const BackupFormatException('This is not a CAT OS backup.');
    }
    final version = map['version'];
    if (version is! int) {
      throw const BackupFormatException('Backup version is missing.');
    }
    if (version > kBackupVersion) {
      throw const BackupFormatException(
          'This backup was made by a newer version of CAT OS. Update the app '
          'and try again.');
    }

    var skipped = 0;
    List<T> parse<T>(String key, T Function(Map<String, Object?>) fromMap) {
      final raw = map[key];
      if (raw == null) return <T>[];
      if (raw is! List) {
        throw BackupFormatException('"$key" has an unexpected shape.');
      }
      final out = <T>[];
      for (final item in raw) {
        if (item is! Map) {
          skipped++;
          continue;
        }
        try {
          out.add(fromMap(Map<String, Object?>.from(item)));
        } on FormatException {
          skipped++;
        } on TypeError {
          skipped++;
        }
      }
      return out;
    }

    final settingsRaw = map['settings'];
    return BackupParseResult(
      BackupData(
        sessions: parse('sessions', SessionRecord.fromMap),
        tasks: parse('tasks', TaskItem.fromMap),
        recurring: parse('recurringTasks', RecurringTask.fromMap),
        mocks: parse('mockTests', MockTest.fromMap),
        topicProgress: parse('topicProgress', TopicProgress.fromMap),
        settings: settingsRaw is Map
            ? Map<String, Object?>.from(settingsRaw)
            : const {},
      ),
      skipped,
    );
  }
}
