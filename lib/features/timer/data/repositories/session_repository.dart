import 'package:cat_os/main.dart';
import 'package:isar/isar.dart';
import '../models/study_session.dart';

class SessionRepository {
  Future<int> saveSession({
    required String subject,
    required int durationSeconds,
    required DateTime startedAt,
    required DateTime endedAt,
  }) async {
    final session = StudySession()
      ..subject = subject
      ..durationSeconds = durationSeconds
      ..startedAt = startedAt
      ..endedAt = endedAt;

    return isar.writeTxn(() async {
      return isar.studySessions.put(session);
    });
  }

  Future<List<StudySession>> getAllSessions() async {
    return isar.studySessions.where().findAll();
  }

  Future<List<StudySession>> getTodaySessions() async {
    final now = DateTime.now();

    final startOfDay = DateTime(
      now.year,
      now.month,
      now.day,
    );

    final endOfDay = startOfDay.add(
      const Duration(days: 1),
    );

    return isar.studySessions
        .where()
        .filter()
        .startedAtBetween(startOfDay, endOfDay)
        .findAll();
  }

  /// Bug fix: previously there was no way to remove a bad session (e.g. the
  /// timer left running overnight by accident) anywhere in the app.
  Future<void> deleteSession(int id) async {
    await isar.writeTxn(() async {
      await isar.studySessions.delete(id);
    });
  }

  // Deliberately no updateSession(): a logged session's duration/subject
  // can't be rewritten after the fact. Delete-and-relog is the only
  // correction path, so the numbers streaks/analytics/weak-area
  // suggestions depend on stay honest rather than freely adjustable.
}
