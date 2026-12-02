import 'sync_models.dart';

/// Pulls remote changes, then pushes local ones.
///
/// Rules (all pure Dart, covered by tests with in-memory fakes):
///  * Local SQLite is always the source of truth for the UI; the cloud is a
///    mirror that other devices read from.
///  * Pull first, so a change made earlier on another phone is never
///    overwritten by an older offline edit made here. Conflicts are decided
///    per record, last writer wins, by the record's own `updated_at`; a
///    deletion is a record too (a "tombstone") carrying the time of deletion.
///    Whatever this phone still has queued after the pull is, by
///    construction, newer than the cloud copy, so it is then pushed.
///  * A failed pull or push throws and leaves the outbox untouched; the
///    cursor only moves after a pull was fully applied, so the next run
///    retries from the same place. Applying is idempotent.
class SyncEngine {
  SyncEngine({
    required this.store,
    required this.cloud,
    required this.prefs,
    this.settings,
    DateTime Function()? now,
    this.batchSize = 400,
  }) : _now = now ?? DateTime.now;

  final LocalSyncStore store;
  final CloudStore cloud;
  final SyncPrefs prefs;
  final SettingsSyncPort? settings;
  final int batchSize;
  final DateTime Function() _now;

  Future<SyncReport> run() async {
    final pull = await _pull();
    final pushed = await _push();
    prefs.lastSyncMs = _now().millisecondsSinceEpoch;
    return SyncReport(
      pushed: pushed,
      applied: pull.applied,
      invalid: pull.invalid,
      keptLocal: pull.keptLocal,
      settingsApplied: pull.settingsApplied,
    );
  }

  // ── push ───────────────────────────────────────────────────────────────

  Future<int> _push() async {
    var total = 0;
    while (true) {
      final entries = await store.pending(limit: batchSize);
      final settingsRecord = await _settingsRecordIfDirty();
      if (entries.isEmpty && settingsRecord == null) return total;

      final records = <CloudRecord>[];
      for (final e in entries) {
        records.add(await _recordFor(e));
      }
      if (settingsRecord != null) records.add(settingsRecord.$1);

      await cloud.upsertAll(records);
      await store.clearEntries(entries);
      if (settingsRecord != null) {
        await settings!.markClean(settingsRecord.$2);
      }
      total += records.length;
      if (entries.length < batchSize) return total;
    }
  }

  Future<CloudRecord> _recordFor(OutboxEntry e) async {
    if (!e.isDelete) {
      final row = await store.readRow(e.table, e.id);
      if (row != null) {
        final updated = row['updated_at'];
        return CloudRecord(
          table: e.table,
          id: e.id,
          updatedAt: updated is int ? updated : e.ts,
          deleted: false,
          payload: row,
        );
      }
      // The row vanished after the entry was written: it is a deletion.
    }
    return CloudRecord(
      table: e.table,
      id: e.id,
      updatedAt: e.ts,
      deleted: true,
    );
  }

  Future<(CloudRecord, int)?> _settingsRecordIfDirty() async {
    final s = settings;
    if (s == null || !s.dirty) return null;
    final at = s.updatedAt;
    return (
      CloudRecord(
        table: kSettingsRecordTable,
        id: kSettingsRecordId,
        // Time 0 means "never changed here" (set when linking an account). It
        // is uploaded as 1 so that a device with nothing yet still takes it.
        updatedAt: at > 0 ? at : 1,
        deleted: false,
        payload: s.toPayload(),
      ),
      at,
    );
  }

  // ── pull ───────────────────────────────────────────────────────────────

  Future<_PullResult> _pull() async {
    final changes = await cloud.changesSince(prefs.cursorMicros);

    final tableRecords = <CloudRecord>[];
    CloudRecord? remoteSettings;
    for (final r in changes.records) {
      if (r.table == kSettingsRecordTable) {
        if (r.id == kSettingsRecordId && !r.deleted) remoteSettings = r;
      } else {
        tableRecords.add(r);
      }
    }

    final result = await store.applyRemote(tableRecords);

    var settingsApplied = false;
    final s = settings;
    if (s != null && remoteSettings != null && remoteSettings.payload != null) {
      if (remoteSettings.updatedAt > s.updatedAt) {
        await s.applyRemote(remoteSettings.payload!, remoteSettings.updatedAt);
        settingsApplied = true;
      } else if (remoteSettings.updatedAt < s.updatedAt) {
        await s.markDirty();
      }
    }

    // Only after everything was applied: a crash before this line re-fetches
    // the same records, which is harmless because applying is idempotent.
    if (changes.cursorMicros > prefs.cursorMicros) {
      prefs.cursorMicros = changes.cursorMicros;
    }

    return _PullResult(
      applied: result.applied,
      invalid: result.invalid,
      keptLocal: result.keptLocal,
      settingsApplied: settingsApplied,
    );
  }
}

class _PullResult {
  const _PullResult({
    required this.applied,
    required this.invalid,
    required this.keptLocal,
    required this.settingsApplied,
  });
  final int applied;
  final int invalid;
  final int keptLocal;
  final bool settingsApplied;
}
