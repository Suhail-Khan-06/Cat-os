import 'package:cat_os/features/account/account_status.dart';
import 'package:cat_os/features/account/auth_service.dart';
import 'package:cat_os/features/sync/sync_controller.dart';
import 'package:cat_os/features/sync/sync_engine.dart';
import 'package:cat_os/features/sync/sync_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/sync_fakes.dart';

Map<String, Object?> session(String id, {int updated = 5000, String? note}) => {
      'id': id,
      'subject': 'qa',
      'started_at': 1000,
      'ended_at': 61000,
      'duration_sec': 60,
      'note': note,
      'created_at': 1000,
      'updated_at': updated,
    };

Map<String, Object?> task(String id,
        {int updated = 5000, String day = '2026-12-02', String? recurringId}) =>
    {
      'id': id,
      'title': 'Practice $id',
      'day': day,
      'done': 0,
      'recurring_id': recurringId,
      'created_at': 1000,
      'updated_at': updated,
    };

/// One simulated phone: its own local store, prefs and settings, sharing a
/// cloud with the other phones.
class Device {
  Device(this.cloud);

  final MemoryCloud cloud;
  final store = MemoryLocalStore();
  final prefs = MemorySyncPrefs();
  final settings = FakeSettingsSync();

  late final SyncEngine engine = SyncEngine(
    store: store,
    cloud: cloud,
    prefs: prefs,
    settings: settings,
    now: () => DateTime.fromMillisecondsSinceEpoch(9000),
  );

  Future<SyncReport> sync() => engine.run();
}

void main() {
  group('decideRemote (last writer wins)', () {
    CloudRecord rec(int u, {bool del = false}) => CloudRecord(
        table: 'tasks', id: 'x', updatedAt: u, deleted: del, payload: del ? null : {});

    test('no local row: apply live records, ignore deletions', () {
      expect(decideRemote(localUpdatedAt: null, remote: rec(5)), RemoteDecision.apply);
      expect(decideRemote(localUpdatedAt: null, remote: rec(5, del: true)),
          RemoteDecision.skip);
    });

    test('newer wins, older loses, equal does nothing', () {
      expect(decideRemote(localUpdatedAt: 4, remote: rec(5)), RemoteDecision.apply);
      expect(decideRemote(localUpdatedAt: 6, remote: rec(5)), RemoteDecision.keepLocal);
      expect(decideRemote(localUpdatedAt: 5, remote: rec(5)), RemoteDecision.skip);
    });

    test('a deletion beats an older or simultaneous edit, loses to a newer edit', () {
      expect(decideRemote(localUpdatedAt: 4, remote: rec(5, del: true)),
          RemoteDecision.deleteLocal);
      expect(decideRemote(localUpdatedAt: 5, remote: rec(5, del: true)),
          RemoteDecision.deleteLocal);
      expect(decideRemote(localUpdatedAt: 6, remote: rec(5, del: true)),
          RemoteDecision.keepLocal);
    });
  });

  group('SyncEngine', () {
    test('first sync uploads every queued record and empties the outbox', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('study_sessions', session('s1'));
      a.store.put('tasks', task('t1'));

      final report = await a.sync();

      expect(report.pushed, 2);
      expect(cloud.docs.keys, containsAll(['study_sessions~s1', 'tasks~t1']));
      expect(a.store.outboxSize, 0);
      expect(a.prefs.lastSyncMs, 9000);
    });

    test('a second run with nothing new pushes nothing and changes nothing', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('study_sessions', session('s1'));
      await a.sync();
      final writes = cloud.upserts;

      final report = await a.sync();

      expect(report.pushed, 0);
      expect(report.applied, 0);
      expect(cloud.upserts, writes);
    });

    test('a new phone receives everything the first phone uploaded', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('study_sessions', session('s1', note: 'hello'));
      a.store.put('tasks', task('t1'));
      await a.sync();

      final b = Device(cloud);
      final report = await b.sync();

      expect(report.applied, 2);
      expect(b.store.row('study_sessions', 's1')!['note'], 'hello');
      expect(b.store.row('tasks', 't1'), isNotNull);
      // What arrived from the cloud must not bounce back.
      expect(b.store.outboxSize, 0);
      expect(b.prefs.cursorMicros, greaterThan(0));
    });

    test('an edit on one phone reaches the other', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('study_sessions', session('s1'));
      await a.sync();
      await b.sync();

      b.store.put('study_sessions', session('s1', updated: 7000, note: 'edited on B'));
      await b.sync();
      await a.sync();

      expect(a.store.row('study_sessions', 's1')!['note'], 'edited on B');
    });

    test('conflicting edits: the later edit wins on both phones', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('study_sessions', session('s1'));
      await a.sync();
      await b.sync();

      a.store.put('study_sessions', session('s1', updated: 7000, note: 'A at 7000'));
      b.store.put('study_sessions', session('s1', updated: 8000, note: 'B at 8000'));
      await a.sync(); // uploads 7000
      await b.sync(); // uploads 8000 (replaces), keeps its own
      await a.sync(); // pulls 8000

      expect(a.store.row('study_sessions', 's1')!['note'], 'B at 8000');
      expect(b.store.row('study_sessions', 's1')!['note'], 'B at 8000');
    });

    test('an older offline edit never overwrites a newer edit made elsewhere', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('study_sessions', session('s1'));
      await a.sync();
      await b.sync();

      b.store.put('study_sessions', session('s1', updated: 9000, note: 'newer, from B'));
      await b.sync();
      // A was offline and edited the same record earlier than B did.
      a.store.put('study_sessions', session('s1', updated: 7000, note: 'older, from A'));

      await a.sync();

      expect(a.store.row('study_sessions', 's1')!['note'], 'newer, from B');
      expect(cloud.docs['study_sessions~s1']!.updatedAt, 9000);
      expect(a.store.outboxSize, 0, reason: 'the superseded edit must be dropped');
    });

    test('a newer local copy that is not queued yet beats an older cloud copy', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('t1'));
      await a.sync();
      await b.sync();
      // B's row is newer than the cloud's but nothing is queued for it.
      b.store.tables['tasks']!['t1'] = task('t1', updated: 9000);

      final report = await b.sync();

      expect(report.keptLocal, 1);
      expect(b.store.row('tasks', 't1')!['updated_at'], 9000);
      expect(cloud.docs['tasks~t1']!.updatedAt, 9000);
    });

    test('a deletion propagates', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('t1'));
      await a.sync();
      await b.sync();
      expect(b.store.row('tasks', 't1'), isNotNull);

      a.store.deleteRow('tasks', 't1', at: 8000);
      await a.sync();
      await b.sync();

      expect(b.store.row('tasks', 't1'), isNull);
      expect(cloud.docs['tasks~t1']!.deleted, isTrue);
    });

    test('an edit made after a deletion on another phone survives it', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('t1'));
      await a.sync();
      await b.sync();

      a.store.deleteRow('tasks', 't1', at: 8000);
      b.store.put('tasks', task('t1', updated: 9000)); // later than the delete
      await a.sync(); // uploads the deletion
      await b.sync(); // B's newer edit beats the deletion and is uploaded
      await a.sync(); // A gets the row back

      expect(b.store.row('tasks', 't1'), isNotNull);
      expect(a.store.row('tasks', 't1'), isNotNull);
      expect(cloud.docs['tasks~t1']!.deleted, isFalse);
    });

    test('a deletion made after another phone\'s edit wins', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('t1'));
      await a.sync();
      await b.sync();

      b.store.put('tasks', task('t1', updated: 7000));
      await b.sync();
      a.store.deleteRow('tasks', 't1', at: 8000); // after B's edit
      await a.sync();
      await b.sync();

      expect(a.store.row('tasks', 't1'), isNull);
      expect(b.store.row('tasks', 't1'), isNull);
      expect(cloud.docs['tasks~t1']!.deleted, isTrue);
    });

    test('an offline deletion older than a remote edit is overruled by it', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('t1'));
      await a.sync();
      await b.sync();

      b.store.put('tasks', task('t1', updated: 9000));
      await b.sync();
      a.store.deleteRow('tasks', 't1', at: 8000); // A was offline, deleted earlier
      await a.sync();

      expect(a.store.row('tasks', 't1'), isNotNull);
      expect(cloud.docs['tasks~t1']!.deleted, isFalse);
      expect(a.store.outboxSize, 0);
    });

    test('delete then Undo before syncing uploads the record, not a deletion', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('tasks', task('t1'));
      a.store.deleteRow('tasks', 't1', at: 8000);
      a.store.put('tasks', task('t1')); // Undo re-inserts the same row

      await a.sync();

      expect(cloud.docs['tasks~t1']!.deleted, isFalse);
    });

    test('a failed upload keeps everything queued; the next run recovers', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('tasks', task('t1'));
      cloud.failWith = const CloudException('offline', offline: true);

      await expectLater(a.sync(), throwsA(isA<CloudException>()));
      expect(a.store.outboxSize, 1);
      expect(a.prefs.cursorMicros, 0);
      expect(a.prefs.lastSyncMs, isNull);

      cloud.failWith = null;
      await a.sync();
      expect(a.store.outboxSize, 0);
      expect(cloud.docs, contains('tasks~t1'));
    });

    test('a record changed while its upload was in flight stays queued', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.store.put('tasks', task('t1'));
      cloud.onUpsert = () => a.store.put('tasks', task('t1', updated: 7000));

      await a.sync();

      expect(a.store.queued('tasks', 't1'), isTrue);
      cloud.onUpsert = null;
      await a.sync();
      expect(cloud.docs['tasks~t1']!.updatedAt, 7000);
      expect(a.store.outboxSize, 0);
    });

    test('corrupt cloud records are skipped and counted; valid ones still apply', () async {
      final cloud = MemoryCloud();
      cloud.docs['study_sessions~bad'] = CloudRecord(
        table: 'study_sessions',
        id: 'bad',
        updatedAt: 5000,
        deleted: false,
        payload: {'id': 'bad', 'duration_sec': 'lots', 'started_at': 1, 'ended_at': 2},
      );
      cloud.docs['tasks~wrongtype'] = CloudRecord(
        table: 'tasks',
        id: 'wrongtype',
        updatedAt: 5000,
        deleted: false,
        payload: {'id': 'wrongtype', 'title': 'x', 'day': 12345},
      );
      cloud.docs['unknown_table~z'] = const CloudRecord(
          table: 'unknown_table', id: 'z', updatedAt: 5000, deleted: false, payload: {});
      cloud.docs['tasks~ok'] = CloudRecord(
          table: 'tasks', id: 'ok', updatedAt: 5000, deleted: false, payload: task('ok'));
      for (final k in cloud.docs.keys) {
        cloud.stamps[k] = 2000000;
      }

      final b = Device(cloud);
      final report = await b.sync();

      expect(report.invalid, 3);
      expect(report.applied, 1);
      expect(b.store.row('tasks', 'ok'), isNotNull);
      expect(b.store.row('study_sessions', 'bad'), isNull);
    });

    test('the cloud timestamp wins over a bogus payload timestamp', () async {
      final cloud = MemoryCloud();
      cloud.docs['tasks~t1'] = CloudRecord(
        table: 'tasks',
        id: 't1',
        updatedAt: 7000,
        deleted: false,
        payload: task('t1', updated: 1),
      );
      cloud.stamps['tasks~t1'] = 2000000;

      final b = Device(cloud);
      await b.sync();

      expect(b.store.row('tasks', 't1')!['updated_at'], 7000);
    });

    test('a repeating task already present for that day is not duplicated', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      final b = Device(cloud);
      a.store.put('tasks', task('r1:2026-12-02', recurringId: 'r1'));
      b.store.put('tasks', task('other-id', recurringId: 'r1'));
      await a.sync();

      final report = await b.sync();

      expect(report.applied, 0);
      expect(b.store.row('tasks', 'r1:2026-12-02'), isNull);
      expect(b.store.row('tasks', 'other-id'), isNotNull);
    });

    test('pushes more than one batch', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      for (var i = 0; i < 1000; i++) {
        a.store.put('tasks', task('t$i'));
      }
      final report = await a.sync();
      expect(report.pushed, 1000);
      expect(cloud.docs.length, 1000);
      expect(a.store.outboxSize, 0);
    });
  });

  group('settings sync', () {
    test('a fresh phone adopts the cloud settings', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.settings
        ..updatedAt = 5000
        ..dirty = true
        ..name = 'Asha';
      await a.sync();
      expect(a.settings.dirty, isFalse);

      final b = Device(cloud);
      final report = await b.sync();

      expect(report.settingsApplied, isTrue);
      expect(b.settings.name, 'Asha');
      expect(b.settings.dirty, isFalse);
    });

    test('newer local settings win and are uploaded', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.settings
        ..updatedAt = 5000
        ..dirty = true
        ..name = 'Old';
      await a.sync();

      final b = Device(cloud);
      b.settings
        ..updatedAt = 8000
        ..dirty = false
        ..name = 'New';
      await b.sync();
      await a.sync();

      expect(b.settings.name, 'New');
      expect(a.settings.name, 'New');
    });

    test('a settings change made during an upload stays dirty', () async {
      final cloud = MemoryCloud();
      final a = Device(cloud);
      a.settings
        ..updatedAt = 5000
        ..dirty = true;
      cloud.onUpsert = () => a.settings.updatedAt = 6000;
      await a.sync();
      expect(a.settings.dirty, isTrue);
    });
  });

  group('account status text', () {
    final now = DateTime.fromMillisecondsSinceEpoch(10 * 60 * 60 * 1000);

    test('relative time', () {
      int ago(Duration d) => now.subtract(d).millisecondsSinceEpoch;
      expect(relativeTime(ago(const Duration(seconds: 10)), now: now), 'just now');
      expect(relativeTime(ago(const Duration(minutes: 5)), now: now), '5 min ago');
      expect(relativeTime(ago(const Duration(hours: 3)), now: now), '3 h ago');
      expect(relativeTime(ago(const Duration(days: 2)), now: now), '2 d ago');
    });

    test('guest, not configured and signed-in lines', () {
      const user = AuthUser(uid: 'u', email: 'a@b.co');
      final synced = SyncState(
        phase: SyncPhase.idle,
        lastSyncMs: now.subtract(const Duration(minutes: 2)).millisecondsSinceEpoch,
      );
      expect(
        describeAccount(configured: false, user: null, sync: const SyncState()),
        contains('not set up'),
      );
      expect(
        describeAccount(configured: true, user: null, sync: const SyncState()),
        startsWith('Guest'),
      );
      expect(
        describeAccount(configured: true, user: user, sync: synced, now: now),
        'a@b.co: synced 2 min ago',
      );
      expect(
        describeSync(const SyncState(phase: SyncPhase.waiting)),
        'Waiting for a connection',
      );
      expect(
        describeSync(const SyncState(phase: SyncPhase.idle, ownerConflict: true)),
        contains('Choose'),
      );
    });

    test('auth errors are explained in plain language', () {
      expect(friendlyAuthMessage('wrong-password'), contains('incorrect'));
      expect(friendlyAuthMessage('invalid-credential'), contains('incorrect'));
      expect(friendlyAuthMessage('email-already-in-use'), contains('already exists'));
      expect(friendlyAuthMessage('network-request-failed'), contains('No connection'));
      expect(friendlyAuthMessage('something-new'), contains('something-new'));
    });
  });
}
