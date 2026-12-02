import 'package:sqflite/sqflite.dart';

import '../../core/db/app_database.dart';
import 'remote_applier.dart';
import 'sync_models.dart';
import 'sync_schema.dart';

/// [LocalSyncStore] on the app's SQLite database.
class SqliteSyncStore implements LocalSyncStore {
  SqliteSyncStore(this._db);
  final Database _db;

  @override
  Future<List<OutboxEntry>> pending({int limit = 400}) async {
    final rows = await _db.query('sync_outbox', orderBy: 'ts ASC', limit: limit);
    return [
      for (final r in rows)
        OutboxEntry(
          table: r['tbl']! as String,
          id: r['id']! as String,
          isDelete: r['op'] == 'd',
          ts: r['ts']! as int,
          rev: r['rev']! as int,
        ),
    ];
  }

  @override
  Future<int> pendingCount() async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS n FROM sync_outbox');
    return (rows.first['n'] as int?) ?? 0;
  }

  @override
  Future<Map<String, Object?>?> readRow(String table, String id) async {
    if (!kSyncedTables.contains(table)) return null;
    final rows = await _db.query(table, where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : Map<String, Object?>.of(rows.first);
  }

  @override
  Future<void> clearEntries(List<OutboxEntry> entries) async {
    if (entries.isEmpty) return;
    final batch = _db.batch();
    for (final e in entries) {
      batch.delete('sync_outbox',
          where: 'tbl = ? AND id = ? AND rev = ?',
          whereArgs: [e.table, e.id, e.rev]);
    }
    await batch.commit(noResult: true);
  }

  @override
  Future<ApplyResult> applyRemote(List<CloudRecord> records) {
    return _db.transaction((txn) async {
      // Triggers are off for the duration of this transaction. If anything
      // throws, the transaction (including this flag) is rolled back.
      await txn.rawUpdate("UPDATE sync_meta SET v = '1' WHERE k = 'applying'");
      final result = await applyRemoteRecords(records, _TxnTarget(txn));
      await txn.rawUpdate("UPDATE sync_meta SET v = '0' WHERE k = 'applying'");
      return result;
    });
  }

  @override
  Future<void> wipe() => AppDatabase.wipe(_db);

  @override
  Future<void> enqueueAll({required bool dropDeletes}) async {
    await _db.transaction((txn) async {
      if (dropDeletes) {
        await txn.delete('sync_outbox', where: "op = 'd'");
      }
      for (final table in kSyncedTables) {
        await txn.execute(seedOutboxFor(table));
      }
    });
  }
}

class _TxnTarget implements ApplyTarget {
  _TxnTarget(this._txn);
  final Transaction _txn;

  @override
  Future<int?> localUpdatedAt(String table, String id) async {
    final rows = await _txn.query(table,
        columns: ['updated_at'], where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : rows.first['updated_at'] as int?;
  }

  @override
  Future<PendingChange?> pendingChange(String table, String id) async {
    final rows = await _txn.query('sync_outbox',
        columns: ['op', 'ts'],
        where: 'tbl = ? AND id = ?',
        whereArgs: [table, id],
        limit: 1);
    if (rows.isEmpty) return null;
    return PendingChange(
        isDelete: rows.first['op'] == 'd', ts: rows.first['ts']! as int);
  }

  @override
  Future<void> dropPending(String table, String id) => _txn.delete(
        'sync_outbox',
        where: 'tbl = ? AND id = ?',
        whereArgs: [table, id],
      );

  @override
  Future<void> write(String table, Map<String, Object?> row) =>
      _txn.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);

  @override
  Future<void> remove(String table, String id) =>
      _txn.delete(table, where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> queueLocal(String table, String id, int ts) => _txn.rawInsert(
        'INSERT OR REPLACE INTO sync_outbox (tbl, id, op, ts, rev) '
        "VALUES (?, ?, 'u', ?, COALESCE((SELECT rev FROM sync_outbox "
        'WHERE tbl = ? AND id = ?), 0) + 1)',
        [table, id, ts, table, id],
      );

  @override
  Future<bool> recurringSlotTaken(
      String recurringId, String day, String exceptId) async {
    final rows = await _txn.query('tasks',
        columns: ['id'],
        where: 'recurring_id = ? AND day = ? AND id != ?',
        whereArgs: [recurringId, day, exceptId],
        limit: 1);
    return rows.isNotEmpty;
  }
}
