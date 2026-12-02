import 'package:flutter/foundation.dart';

/// Name used for the settings record in the cloud (not an SQLite table).
const String kSettingsRecordTable = 'settings';
const String kSettingsRecordId = 'app';

/// One pending local change, read from `sync_outbox`.
@immutable
class OutboxEntry {
  const OutboxEntry({
    required this.table,
    required this.id,
    required this.isDelete,
    required this.ts,
    required this.rev,
  });

  final String table;
  final String id;
  final bool isDelete;

  /// When the change happened (epoch ms, device clock).
  final int ts;

  /// Incremented each time the entry is rewritten; used to avoid clearing an
  /// entry that changed while a push was in flight.
  final int rev;
}

/// A record as stored in the cloud: one document per (table, id).
@immutable
class CloudRecord {
  const CloudRecord({
    required this.table,
    required this.id,
    required this.updatedAt,
    required this.deleted,
    this.payload,
  });

  final String table;
  final String id;

  /// The record's own last-change time (epoch ms), used to pick a winner when
  /// two devices changed the same record. For a deletion: when it was deleted.
  final int updatedAt;
  final bool deleted;

  /// Row columns; null for a deletion marker.
  final Map<String, Object?>? payload;

  String get docId => '$table~$id';
}

@immutable
class CloudChanges {
  const CloudChanges(this.records, this.cursorMicros);
  final List<CloudRecord> records;

  /// Largest server timestamp seen (microseconds since epoch); the next pull
  /// starts here.
  final int cursorMicros;
}

/// Thrown by cloud implementations. [message] is safe to show to the user.
class CloudException implements Exception {
  const CloudException(this.message, {this.offline = false});
  final String message;
  final bool offline;
  @override
  String toString() => 'CloudException($message)';
}

abstract class CloudStore {
  /// Writes (creates or replaces) the records. Must stamp each with a server
  /// timestamp so other devices can fetch "everything since X".
  Future<void> upsertAll(List<CloudRecord> records);

  /// Every record whose server timestamp is >= [cursorMicros].
  Future<CloudChanges> changesSince(int cursorMicros);

  /// Deletes every record of the signed-in user, deletion markers included.
  /// Used when the account itself is deleted.
  Future<void> deleteAll();

  /// Replaces every record with an empty deletion marker dated [deletedAtMs]
  /// or later, so other devices remove their copies too.
  Future<void> eraseAll({required int deletedAtMs});
}

/// What a pull did to the local database.
@immutable
class ApplyResult {
  const ApplyResult({
    this.applied = 0,
    this.invalid = 0,
    this.keptLocal = 0,
  });

  /// Rows inserted, replaced or deleted locally.
  final int applied;

  /// Remote records that failed validation and were ignored.
  final int invalid;

  /// Remote records older than the local copy; the local copy was queued to
  /// be pushed instead.
  final int keptLocal;
}

abstract class LocalSyncStore {
  Future<List<OutboxEntry>> pending({int limit = 400});
  Future<int> pendingCount();
  Future<Map<String, Object?>?> readRow(String table, String id);

  /// Removes entries that have not changed since they were read.
  Future<void> clearEntries(List<OutboxEntry> entries);

  /// Applies remote records with last-writer-wins, atomically, without
  /// echoing them back into the outbox.
  Future<ApplyResult> applyRemote(List<CloudRecord> records);

  /// Queues every local record for upload. With [dropDeletes], pending
  /// deletion markers are discarded first (used when a different account is
  /// linked: deletions made before the link do not apply to its cloud copy).
  Future<void> enqueueAll({required bool dropDeletes});

  /// Removes every local record and pending change, without queueing deletions.
  Future<void> wipe();
}

/// Small persisted facts about the sync link.
abstract class SyncPrefs {
  int get cursorMicros;
  set cursorMicros(int value);
  int? get lastSyncMs;
  set lastSyncMs(int? value);

  /// The account whose cloud copy this device's data is linked to.
  String? get ownerUid;
  set ownerUid(String? value);
}

/// The settings record (name, daily target, exam date) travels with the data
/// so a new device starts with the same setup. Theme and reminder stay
/// per-device.
abstract class SettingsSyncPort {
  /// Epoch ms of the last local change; 0 if settings were never touched.
  int get updatedAt;
  bool get dirty;
  Map<String, Object?> toPayload();

  /// Clears the dirty flag if [updatedAt] is still [atUpdatedAt].
  Future<void> markClean(int atUpdatedAt);
  Future<void> markDirty();
  Future<void> applyRemote(Map<String, Object?> payload, int updatedAt);
}

enum RemoteDecision { apply, deleteLocal, keepLocal, skip }

/// Last-writer-wins. [localUpdatedAt] is null when no local row exists.
/// Equal timestamps keep the local copy (nothing to do); a deletion beats a
/// change made at the same instant.
RemoteDecision decideRemote({
  required int? localUpdatedAt,
  required CloudRecord remote,
}) {
  if (remote.deleted) {
    if (localUpdatedAt == null) return RemoteDecision.skip;
    return remote.updatedAt >= localUpdatedAt
        ? RemoteDecision.deleteLocal
        : RemoteDecision.keepLocal;
  }
  if (localUpdatedAt == null) return RemoteDecision.apply;
  if (remote.updatedAt > localUpdatedAt) return RemoteDecision.apply;
  if (remote.updatedAt < localUpdatedAt) return RemoteDecision.keepLocal;
  return RemoteDecision.skip;
}

@immutable
class SyncReport {
  const SyncReport({
    this.pushed = 0,
    this.applied = 0,
    this.invalid = 0,
    this.keptLocal = 0,
    this.settingsApplied = false,
  });

  final int pushed;
  final int applied;
  final int invalid;
  final int keptLocal;
  final bool settingsApplied;

  bool get changedLocalData => applied > 0 || settingsApplied;
}
