import '../mocks/mock_test.dart';
import '../sessions/session_record.dart';
import '../syllabus/topic_progress.dart';
import '../tasks/task_models.dart';

/// Validates a record received from the cloud and returns exactly the columns
/// of the matching SQLite table. Throws [FormatException] for anything that
/// is not a valid record, so corrupt or hand-edited cloud data is skipped
/// rather than written to the local database.
typedef RowNormalizer = Map<String, Object?> Function(Map<String, Object?> raw);

final Map<String, RowNormalizer> kRowNormalizers = {
  'study_sessions': (m) => SessionRecord.fromMap(m).toMap(),
  'recurring_tasks': (m) => RecurringTask.fromMap(m).toMap(),
  'tasks': (m) => TaskItem.fromMap(m).toMap(),
  'mock_tests': (m) => MockTest.fromMap(m).toMap(),
  'topic_progress': (m) => TopicProgress.fromMap(m).toMap(),
};
