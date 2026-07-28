import 'package:isar/isar.dart';

part 'daily_goal.g.dart';

@collection
class DailyGoal {
  Id id = Isar.autoIncrement;

  late String title;
  late bool completed;
  late DateTime createdAt;
}
