import 'package:isar/isar.dart';

part 'study_session.g.dart';

@collection
class StudySession {
  Id id = Isar.autoIncrement;

  late String subject;

  late int durationSeconds;

  late DateTime startedAt;

  late DateTime endedAt;
}