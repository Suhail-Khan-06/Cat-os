import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../features/sync/sync_schema.dart';

/// Opens the on-device SQLite database and owns its schema + migrations.
///
/// Migration policy (this is what protects user data across app updates):
///  * `_schemaVersion` is bumped for every schema change.
///  * Every bump adds a step to [_migrations] that upgrades from
///    `version - 1` to `version`. Steps never drop user tables.
///  * `onCreate` for a fresh install runs the exact same steps in order, so a
///    new install and an upgraded install end up with identical schemas.
class AppDatabase {
  AppDatabase._();

  static const String fileName = 'cat_os.db';
  static const int _schemaVersion = 3;

  static final Map<int, Future<void> Function(Database db)> _migrations = {
    1: _v1,
    2: _v2,
    3: _v3,
  };

  static Future<String> path() async =>
      p.join(await getDatabasesPath(), fileName);

  static Future<Database> open({String? overridePath}) async {
    return openDatabase(
      overridePath ?? await path(),
      version: _schemaVersion,
      onCreate: (db, version) async {
        for (var v = 1; v <= version; v++) {
          await _migrations[v]!(db);
        }
      },
      onUpgrade: (db, from, to) async {
        for (var v = from + 1; v <= to; v++) {
          final step = _migrations[v];
          if (step == null) {
            throw StateError('Missing database migration to v$v');
          }
          await step(db);
        }
      },
    );
  }

  /// Removes every row from every user table (Settings > Delete all data) and
  /// forgets all pending sync work. Triggers are switched off while doing so,
  /// so the wipe itself does not queue thousands of deletions.
  static Future<void> wipe(Database db) async {
    await db.transaction((txn) async {
      await txn.rawUpdate("UPDATE sync_meta SET v = '1' WHERE k = 'applying'");
      for (final t in tables) {
        await txn.delete(t);
      }
      await txn.delete('sync_outbox');
      await txn.rawUpdate("UPDATE sync_meta SET v = '0' WHERE k = 'applying'");
    });
  }

  static const List<String> tables = kSyncedTables;

  // ── v1 ────────────────────────────────────────────────────────────────
  // Every table: TEXT uuid primary key + created/updated epoch-millis, so
  // records can be merged from a backup (and later synced) without collisions.
  static Future<void> _v1(Database db) async {
    await db.execute('''
      CREATE TABLE study_sessions (
        id TEXT PRIMARY KEY,
        subject TEXT NOT NULL,
        started_at INTEGER NOT NULL,
        ended_at INTEGER NOT NULL,
        duration_sec INTEGER NOT NULL,
        note TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await db.execute(
        'CREATE INDEX idx_sessions_started ON study_sessions(started_at)');

    await db.execute('''
      CREATE TABLE recurring_tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');

    // `day` is a local calendar date (yyyy-MM-dd), not an instant.
    await db.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        day TEXT NOT NULL,
        done INTEGER NOT NULL DEFAULT 0,
        recurring_id TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await db.execute('CREATE INDEX idx_tasks_day ON tasks(day)');
    // One instance of a repeating task per day, enforced by the database so a
    // double-run of the daily generator can never create duplicates.
    await db.execute('''
      CREATE UNIQUE INDEX idx_tasks_recurring_day
      ON tasks(recurring_id, day) WHERE recurring_id IS NOT NULL''');

    // Scores are REAL and nullable: "not entered" is NULL, never 0.
    await db.execute('''
      CREATE TABLE mock_tests (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        taken_on TEXT NOT NULL,
        total_score REAL,
        percentile REAL,
        qa_score REAL,
        varc_score REAL,
        dilr_score REAL,
        tags TEXT NOT NULL DEFAULT '',
        note TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await db.execute('CREATE INDEX idx_mocks_taken ON mock_tests(taken_on)');
  }

  // ── v2 ────────────────────────────────────────────────────────────────
  // Syllabus + spaced revision. Purely additive: existing tables and rows are
  // untouched, so upgrading from v1 keeps every session, task and mock.
  // `id` is the catalog topic id (a stable natural key), which makes backup
  // merges idempotent.
  static Future<void> _v2(Database db) async {
    await db.execute('''
      CREATE TABLE topic_progress (
        id TEXT PRIMARY KEY,
        step INTEGER NOT NULL,
        last_studied TEXT NOT NULL,
        next_due TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )''');
    await db.execute(
        'CREATE INDEX idx_topics_due ON topic_progress(next_due)');
  }

  // ── v3 ────────────────────────────────────────────────────────────────
  // Change tracking for cloud sync. Purely additive: an outbox table, a small
  // key/value table and triggers. No user table is altered, and every record
  // that exists today is queued once so the first sign-in uploads it.
  static Future<void> _v3(Database db) async {
    await db.execute(kCreateOutbox);
    await db.execute(kCreateMeta);
    await db.execute(kSeedMeta);
    for (final table in kSyncedTables) {
      for (final sql in triggersFor(table)) {
        await db.execute(sql);
      }
      await db.execute(seedOutboxFor(table));
    }
  }
}
