import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/providers.dart';
import 'mock_test.dart';

class MockRepository {
  MockRepository(this._db);
  final Database _db;

  static const table = 'mock_tests';

  /// Newest first (by test date, then by when it was logged).
  Future<List<MockTest>> all() async {
    final rows = await _db.query(table, orderBy: 'taken_on DESC, created_at DESC');
    final result = <MockTest>[];
    for (final r in rows) {
      try {
        result.add(MockTest.fromMap(r));
      } on FormatException {
        continue;
      }
    }
    return result;
  }

  Future<void> upsert(MockTest m) => _db.insert(
        table,
        m.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

  Future<void> delete(String id) =>
      _db.delete(table, where: 'id = ?', whereArgs: [id]);
}

final mockRepositoryProvider = Provider<MockRepository>(
  (ref) => MockRepository(ref.watch(databaseProvider)),
);
