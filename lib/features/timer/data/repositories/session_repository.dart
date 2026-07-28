import 'package:cat_os/main.dart';
import 'package:isar/isar.dart';
import '../models/study_session.dart';

class SessionRepository {
  Future<void> saveSession({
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

    await isar.writeTxn(() async {
      await isar.studySessions.put(session);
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
}
