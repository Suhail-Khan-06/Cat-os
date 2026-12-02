import 'dart:async';
import 'dart:math' as math;

import 'package:cat_os/features/account/auth_service.dart';
import 'package:cat_os/features/sync/remote_applier.dart';
import 'package:cat_os/features/sync/sync_models.dart';

class _Entry {
  _Entry(this.isDelete, this.ts, this.rev);
  bool isDelete;
  int ts;
  int rev;
}

/// In-memory [LocalSyncStore] that mimics what the SQLite triggers do:
/// [put] and [remove] queue an outbox entry (one per record, rev counted),
/// while [applyRemote] writes without queueing.
class MemoryLocalStore implements LocalSyncStore, ApplyTarget {
  final Map<String, Map<String, Map<String, Object?>>> tables = {};
  final Map<String, _Entry> _outbox = {};
  int clock = 1000;

  Map<String, Map<String, Object?>> _t(String table) =>
      tables.putIfAbsent(table, () => {});

  Map<String, Object?>? row(String table, String id) => _t(table)[id];
  int get outboxSize => _outbox.length;
  bool queued(String table, String id) => _outbox.containsKey('$table|$id');
  bool queuedAsDelete(String table, String id) =>
      _outbox['$table|$id']?.isDelete ?? false;

  void _queue(String table, String id, bool isDelete, int ts) {
    final e = _outbox['$table|$id'];
    _outbox['$table|$id'] = _Entry(isDelete, ts, (e?.rev ?? 0) + 1);
  }

  /// Like an INSERT/UPDATE of an app row.
  void put(String table, Map<String, Object?> row) {
    _t(table)[row['id']! as String] = Map.of(row);
    _queue(table, row['id']! as String, false, row['updated_at']! as int);
  }

  /// Like a DELETE of an app row.
  void deleteRow(String table, String id, {int? at}) {
    _t(table).remove(id);
    _queue(table, id, true, at ?? ++clock);
  }

  // ── LocalSyncStore ──────────────────────────────────────────────────────

  @override
  Future<List<OutboxEntry>> pending({int limit = 400}) async {
    final entries = _outbox.entries.toList()
      ..sort((a, b) => a.value.ts.compareTo(b.value.ts));
    return [
      for (final e in entries.take(limit))
        OutboxEntry(
          table: e.key.split('|').first,
          id: e.key.split('|').last,
          isDelete: e.value.isDelete,
          ts: e.value.ts,
          rev: e.value.rev,
        ),
    ];
  }

  @override
  Future<int> pendingCount() async => _outbox.length;

  @override
  Future<Map<String, Object?>?> readRow(String table, String id) async {
    final r = _t(table)[id];
    return r == null ? null : Map.of(r);
  }

  @override
  Future<void> clearEntries(List<OutboxEntry> entries) async {
    for (final e in entries) {
      final cur = _outbox['${e.table}|${e.id}'];
      if (cur != null && cur.rev == e.rev) _outbox.remove('${e.table}|${e.id}');
    }
  }

  @override
  Future<ApplyResult> applyRemote(List<CloudRecord> records) =>
      applyRemoteRecords(records, this);

  @override
  Future<void> enqueueAll({required bool dropDeletes}) async {
    if (dropDeletes) _outbox.removeWhere((_, e) => e.isDelete);
    for (final t in tables.entries) {
      for (final r in t.value.values) {
        _queue(t.key, r['id']! as String, false, r['updated_at']! as int);
      }
    }
  }

  @override
  Future<void> wipe() async {
    tables.clear();
    _outbox.clear();
  }

  // ── ApplyTarget ─────────────────────────────────────────────────────────

  @override
  Future<int?> localUpdatedAt(String table, String id) async =>
      _t(table)[id]?['updated_at'] as int?;

  @override
  Future<PendingChange?> pendingChange(String table, String id) async {
    final e = _outbox['$table|$id'];
    return e == null ? null : PendingChange(isDelete: e.isDelete, ts: e.ts);
  }

  @override
  Future<void> dropPending(String table, String id) async =>
      _outbox.remove('$table|$id');

  @override
  Future<void> write(String table, Map<String, Object?> row) async =>
      _t(table)[row['id']! as String] = Map.of(row);

  @override
  Future<void> remove(String table, String id) async => _t(table).remove(id);

  @override
  Future<void> queueLocal(String table, String id, int ts) async =>
      _queue(table, id, false, ts);

  @override
  Future<bool> recurringSlotTaken(
      String recurringId, String day, String exceptId) async {
    return _t('tasks').values.any((r) =>
        r['recurring_id'] == recurringId &&
        r['day'] == day &&
        r['id'] != exceptId);
  }
}

/// In-memory cloud. Each call to [upsertAll] gets one server timestamp, like
/// a Firestore batch commit.
class MemoryCloud implements CloudStore {
  final Map<String, CloudRecord> docs = {};
  final Map<String, int> stamps = {};
  int serverMicros = 1000000;
  int upserts = 0;
  Object? failWith;
  void Function()? onUpsert;

  /// When set, a pull waits here, to test what happens during a slow sync.
  Completer<void>? gate;

  @override
  Future<void> upsertAll(List<CloudRecord> records) async {
    final f = failWith;
    if (f != null) throw f;
    onUpsert?.call();
    serverMicros += 1000;
    for (final r in records) {
      docs[r.docId] = r;
      stamps[r.docId] = serverMicros;
      upserts++;
    }
  }

  @override
  Future<CloudChanges> changesSince(int cursorMicros) async {
    await gate?.future;
    final f = failWith;
    if (f != null) throw f;
    var max = cursorMicros;
    final out = <CloudRecord>[];
    for (final e in docs.entries) {
      final s = stamps[e.key]!;
      if (s >= cursorMicros) {
        out.add(e.value);
        if (s > max) max = s;
      }
    }
    return CloudChanges(out, max);
  }

  @override
  Future<void> deleteAll() async {
    final f = failWith;
    if (f != null) throw f;
    docs.clear();
    stamps.clear();
  }

  @override
  Future<void> eraseAll({required int deletedAtMs}) => upsertAll([
        for (final r in docs.values)
          if (!r.deleted)
            CloudRecord(
              table: r.table,
              id: r.id,
              updatedAt: math.max(r.updatedAt, deletedAtMs),
              deleted: true,
            ),
      ]);
}

class MemorySyncPrefs implements SyncPrefs {
  @override
  int cursorMicros = 0;
  @override
  int? lastSyncMs;
  @override
  String? ownerUid;
}

class FakeSettingsSync implements SettingsSyncPort {
  FakeSettingsSync({this.updatedAt = 0, this.dirty = false, this.name = ''});

  @override
  int updatedAt;
  @override
  bool dirty;
  String name;

  @override
  Map<String, Object?> toPayload() => {'name': name};

  @override
  Future<void> markClean(int atUpdatedAt) async {
    if (updatedAt == atUpdatedAt) dirty = false;
  }

  @override
  Future<void> markDirty() async => dirty = true;

  @override
  Future<void> applyRemote(Map<String, Object?> payload, int at) async {
    name = payload['name'] as String? ?? '';
    updatedAt = at;
    dirty = false;
  }
}

/// A configured [AuthService] with no Firebase behind it.
class FakeAuthService implements AuthService {
  FakeAuthService({this.configured = true, this.user});

  final bool configured;
  AuthUser? user;
  final _changes = StreamController<AuthUser?>.broadcast();
  int signOuts = 0;
  int verificationSends = 0;
  String nextUid = 'uid-1';
  bool verified = false;
  AuthFailure? sendFailure;
  AuthFailure? deleteFailure;

  @override
  bool get isConfigured => configured;

  @override
  AuthUser? get currentUser => user;

  @override
  Stream<AuthUser?> userChanges() async* {
    yield user;
    yield* _changes.stream;
  }

  void _set(AuthUser? u) {
    user = u;
    _changes.add(u);
  }

  @override
  Future<void> signInWithEmail(String email, String password) async {
    if (password == 'wrong-password') {
      throw const AuthFailure('Email or password is incorrect.');
    }
    _set(AuthUser(uid: nextUid, email: email.trim(), usesPassword: true));
  }

  @override
  Future<void> registerWithEmail(String email, String password) =>
      signInWithEmail(email, password);

  @override
  Future<void> signInWithGoogle() async =>
      _set(AuthUser(uid: nextUid, email: 'g@x.co', usesGoogle: true));

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Future<void> signOut() async {
    signOuts++;
    _set(null);
  }

  @override
  Future<void> sendEmailVerification() async {
    final f = sendFailure;
    if (f != null) throw f;
    verificationSends++;
  }

  @override
  Future<bool> refreshEmailVerified() async => verified;

  @override
  Future<void> reauthenticate({String? password}) async {}

  @override
  Future<void> deleteAccount() async {
    final f = deleteFailure;
    if (f != null) throw f;
    _set(null);
  }

  Future<void> dispose() => _changes.close();
}
