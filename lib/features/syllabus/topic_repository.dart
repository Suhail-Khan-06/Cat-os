import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/providers.dart';
import 'topic_progress.dart';

class TopicRepository {
  TopicRepository(this._db);
  final Database _db;

  static const table = 'topic_progress';

  /// Every stored progress row, keyed by topic id. Rows that cannot be
  /// interpreted are skipped (left untouched in the database).
  Future<Map<String, TopicProgress>> all() async {
    final rows = await _db.query(table);
    final result = <String, TopicProgress>{};
    for (final r in rows) {
      try {
        final p = TopicProgress.fromMap(r);
        result[p.topicId] = p;
      } on FormatException {
        continue;
      }
    }
    return result;
  }

  Future<void> upsert(TopicProgress p) => _db.insert(
        table,
        p.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> delete(String topicId) =>
      _db.delete(table, where: 'id = ?', whereArgs: [topicId]);
}

final topicRepositoryProvider = Provider<TopicRepository>(
  (ref) => TopicRepository(ref.watch(databaseProvider)),
);
