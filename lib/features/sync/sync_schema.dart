/// SQL for change tracking (schema v3). The statements are simple templates
/// so that `tool/verify_sync_sql.py` can expand them and run them in an
/// independent SQLite build, in addition to the on-device run.
///
/// How change tracking works
///  * Every synced table gets three triggers (insert / update / delete) that
///    write one row per record into `sync_outbox`: "this record changed" or
///    "this record was deleted". Repositories do not need to know about sync.
///  * `sync_outbox` is keyed by (tbl, id), so a record that changes ten times
///    produces one pending push, and a delete followed by an Undo (re-insert)
///    collapses into a single "changed" entry.
///  * While remote changes are being applied the flag `sync_meta.applying` is
///    '1', which switches the triggers off so pulled data is not echoed back.
///  * Nothing here uses UPSERT (`ON CONFLICT DO UPDATE`): API 24 devices ship
///    an SQLite older than 3.24.
library;

/// Tables that are synced, in dependency order (templates before instances).
const List<String> kSyncedTables = [
  'study_sessions',
  'recurring_tasks',
  'tasks',
  'mock_tests',
  'topic_progress',
];

const String kCreateOutbox = '''
CREATE TABLE sync_outbox (
  tbl TEXT NOT NULL,
  id TEXT NOT NULL,
  op TEXT NOT NULL,
  ts INTEGER NOT NULL,
  rev INTEGER NOT NULL,
  PRIMARY KEY (tbl, id)
)''';

const String kCreateMeta = '''
CREATE TABLE sync_meta (
  k TEXT PRIMARY KEY,
  v TEXT NOT NULL
)''';

const String kSeedMeta = "INSERT INTO sync_meta (k, v) VALUES ('applying', '0')";

/// Milliseconds since the Unix epoch, with millisecond precision.
const String _nowMs = "CAST((julianday('now') - 2440587.5) * 86400000 AS INTEGER)";

/// Three triggers for [table]. The `rev` column counts how often a record's
/// pending entry was rewritten; the pusher only clears an entry whose `rev`
/// is unchanged since it read it, so a change made during a push is never lost.
List<String> triggersFor(String table) {
  String body(String op, String ref) => '''
INSERT OR REPLACE INTO sync_outbox (tbl, id, op, ts, rev)
VALUES ('$table', $ref.id, '$op', $_nowMs,
  COALESCE((SELECT rev FROM sync_outbox WHERE tbl = '$table' AND id = $ref.id), 0) + 1);''';

  const guard = "WHEN (SELECT v FROM sync_meta WHERE k = 'applying') = '0'";
  return [
    'CREATE TRIGGER sync_${table}_ai AFTER INSERT ON $table $guard '
        'BEGIN ${body('u', 'NEW')} END',
    'CREATE TRIGGER sync_${table}_au AFTER UPDATE ON $table $guard '
        'BEGIN ${body('u', 'NEW')} END',
    'CREATE TRIGGER sync_${table}_ad AFTER DELETE ON $table $guard '
        'BEGIN ${body('d', 'OLD')} END',
  ];
}

/// Queues every existing record as "changed". Used when upgrading from v2
/// (existing data has never been tracked) and when an account is first linked.
String seedOutboxFor(String table) => '''
INSERT OR REPLACE INTO sync_outbox (tbl, id, op, ts, rev)
SELECT '$table', id, 'u', updated_at,
  COALESCE((SELECT rev FROM sync_outbox o WHERE o.tbl = '$table' AND o.id = $table.id), 0) + 1
FROM $table''';
