import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/providers.dart';
import 'session_record.dart';

class SessionRepository {
  SessionRepository(this._db);
  final Database _db;

  static const table = 'study_sessions';

  Future<List<SessionRecord>> all() async {
    final rows = await _db.query(table, orderBy: 'started_at DESC');
    final result = <SessionRecord>[];
    for (final row in rows) {
      try {
        result.add(SessionRecord.fromMap(row));
      } on FormatException {
        // A row we cannot interpret must never make the whole history
        // unreadable. It stays in the database untouched.
      }
    }
    return result;
  }

  /// Insert or replace by id. Saving the same session twice (double tap, or a
  /// retry after the app was killed mid-save) therefore never duplicates it.
  Future<void> upsert(SessionRecord s) => _db.insert(
        table,
        s.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> delete(String id) =>
      _db.delete(table, where: 'id = ?', whereArgs: [id]);

  Future<DateTime?> updatedAtOf(String id) async {
    final rows = await _db.query(table,
        columns: ['updated_at'], where: 'id = ?', whereArgs: [id], limit: 1);
    if (rows.isEmpty) return null;
    return DateTime.fromMillisecondsSinceEpoch(rows.first['updated_at']! as int);
  }
}

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => SessionRepository(ref.watch(databaseProvider)),
);
