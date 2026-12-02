import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../sync/sync_models.dart';

/// [CloudStore] on Cloud Firestore (Spark plan; no Cloud Functions, no
/// Storage). Layout: one document per record at
/// `users/{uid}/records/{table}~{id}` with fields
///   t (table), id, u (updatedAt ms), del (bool), p (row map), s (server time).
/// The security rules in `firebase/firestore.rules` restrict every read and
/// write to the signed-in user's own `users/{uid}` subtree.
class FirestoreCloudStore implements CloudStore {
  FirestoreCloudStore(this.uid, {FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final String uid;
  final FirebaseFirestore _db;

  static const _page = 300;
  static const _batch = 400; // Firestore allows 500 operations per batch.
  static const _timeout = Duration(seconds: 25);

  CollectionReference<Map<String, dynamic>> get _records =>
      _db.collection('users').doc(uid).collection('records');

  @override
  Future<void> upsertAll(List<CloudRecord> records) async {
    for (var i = 0; i < records.length; i += _batch) {
      final chunk = records.sublist(i, math.min(i + _batch, records.length));
      final batch = _db.batch();
      for (final r in chunk) {
        batch.set(_records.doc(r.docId), {
          't': r.table,
          'id': r.id,
          'u': r.updatedAt,
          'del': r.deleted,
          'p': r.deleted ? null : r.payload,
          's': FieldValue.serverTimestamp(),
        });
      }
      // Firestore keeps an offline write queued and never completes the
      // future until it reaches the server, so offline shows up as a timeout.
      await _run(() => batch.commit());
    }
  }

  @override
  Future<CloudChanges> changesSince(int cursorMicros) async {
    final out = <CloudRecord>[];
    var maxMicros = cursorMicros;
    DocumentSnapshot<Map<String, dynamic>>? last;

    while (true) {
      var q = _records
          .where('s',
              isGreaterThanOrEqualTo:
                  Timestamp.fromMicrosecondsSinceEpoch(cursorMicros))
          .orderBy('s')
          .limit(_page);
      if (last != null) q = q.startAfterDocument(last);

      final snap = await _run(() => q.get(const GetOptions(source: Source.server)));
      for (final doc in snap.docs) {
        final d = doc.data();
        final stamp = d['s'];
        if (stamp is Timestamp) {
          maxMicros = math.max(maxMicros, stamp.microsecondsSinceEpoch);
        }
        final t = d['t'];
        final id = d['id'];
        final u = d['u'];
        if (t is! String || id is! String || u is! int) continue;
        final p = d['p'];
        out.add(CloudRecord(
          table: t,
          id: id,
          updatedAt: u,
          deleted: d['del'] == true,
          payload: p is Map ? Map<String, Object?>.from(p) : null,
        ));
      }
      if (snap.docs.length < _page) break;
      last = snap.docs.last;
    }
    return CloudChanges(out, maxMicros);
  }

  /// A write that timed out earlier stays queued inside the SDK. Let it land
  /// before deleting, so it cannot recreate a document afterwards.
  Future<void> _flush() => _run(() => _db.waitForPendingWrites());

  @override
  Future<void> eraseAll({required int deletedAtMs}) async {
    await _flush();
    while (true) {
      final snap = await _run(() => _records
          .where('del', isEqualTo: false)
          .limit(_batch)
          .get(const GetOptions(source: Source.server)));
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        final d = doc.data();
        final t = d['t'];
        final id = d['id'];
        final u = d['u'];
        if (t is String && id is String && doc.id == '$t~$id') {
          batch.set(doc.reference, {
            't': t,
            'id': id,
            'u': u is int ? math.max(u, deletedAtMs) : deletedAtMs,
            'del': true,
            'p': null,
            's': FieldValue.serverTimestamp(),
          });
        } else {
          batch.delete(doc.reference); // not a record the app wrote
        }
      }
      await _run(() => batch.commit());
    }
  }

  @override
  Future<void> deleteAll() async {
    await _flush();
    while (true) {
      final snap = await _run(
          () => _records.limit(_batch).get(const GetOptions(source: Source.server)));
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await _run(() => batch.commit());
    }
  }

  Future<T> _run<T>(Future<T> Function() action) async {
    try {
      return await action().timeout(_timeout);
    } on TimeoutException {
      throw const CloudException(
          'Could not reach the cloud. Your changes are saved on this device and will sync later.',
          offline: true);
    } on FirebaseException catch (e) {
      throw CloudException(_message(e.code), offline: e.code == 'unavailable');
    }
  }

  static String _message(String code) {
    switch (code) {
      case 'unavailable':
        return 'No connection. Your changes are saved on this device and will sync later.';
      case 'permission-denied':
        return 'The cloud refused access. Check that the Firestore rules from '
            'firebase/firestore.rules are published.';
      case 'resource-exhausted':
        return 'The free daily cloud quota is used up. Sync resumes tomorrow; nothing is lost.';
      case 'unauthenticated':
        return 'Sign in again to keep syncing.';
      case 'failed-precondition':
        return 'The cloud database is not ready. Create the Firestore database in the Firebase console.';
      default:
        return 'Cloud sync failed ($code). It will retry.';
    }
  }
}
