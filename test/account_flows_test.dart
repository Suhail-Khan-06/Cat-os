import 'dart:async';

import 'package:cat_os/core/providers.dart';
import 'package:cat_os/features/account/auth_service.dart';
import 'package:cat_os/features/account/email_verification.dart';
import 'package:cat_os/features/mocks/mock_repository.dart';
import 'package:cat_os/features/sessions/session_repository.dart';
import 'package:cat_os/features/settings/settings_provider.dart';
import 'package:cat_os/features/sync/sync_controller.dart';
import 'package:cat_os/features/sync/sync_models.dart';
import 'package:cat_os/features/syllabus/topic_repository.dart';
import 'package:cat_os/features/tasks/task_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';
import 'helpers/sync_fakes.dart';

/// Account switching, sign-out and deletion, run through the real
/// [SyncController] with in-memory storage, cloud and sign-in.
class Rig {
  Rig(this.container, this.auth, this.store, this.prefs, this._clouds);

  final ProviderContainer container;
  final FakeAuthService auth;
  final MemoryLocalStore store;
  final SharedPreferences prefs;
  final Map<String, MemoryCloud> _clouds;

  MemoryCloud cloud(String uid) => _clouds.putIfAbsent(uid, MemoryCloud.new);

  SyncController get sync => container.read(syncProvider.notifier);
  SyncState get state => container.read(syncProvider);
  String? get owner => prefs.getString('sync.owner_uid');

  Future<void> signIn([String uid = 'uid-1']) async {
    auth.nextUid = uid;
    await auth.signInWithEmail('$uid@example.com', 'secret1');
    await settle();
  }
}

/// Lets queued microtasks and zero-length timers finish.
Future<void> settle() async {
  for (var i = 0; i < 30; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

Map<String, Object?> task(String id) => {
      'id': id,
      'title': 'Practice $id',
      'day': '2026-12-02',
      'done': 0,
      'recurring_id': null,
      'created_at': 1000,
      'updated_at': 5000,
    };

Future<Rig> makeRig() async {
  SharedPreferences.setMockInitialValues({'settings.onboarded': true});
  final prefs = await SharedPreferences.getInstance();
  final auth = FakeAuthService();
  final store = MemoryLocalStore();
  final clouds = <String, MemoryCloud>{};
  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    sessionRepositoryProvider.overrideWithValue(FakeSessionRepository()),
    mockRepositoryProvider.overrideWithValue(FakeMockRepository()),
    taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
    topicRepositoryProvider.overrideWithValue(FakeTopicRepository()),
    authServiceProvider.overrideWithValue(auth),
    localSyncStoreProvider.overrideWithValue(store),
    cloudStoreFactoryProvider.overrideWithValue(
        (uid) => clouds.putIfAbsent(uid, MemoryCloud.new)),
  ]);
  addTearDown(container.dispose);
  container.listen(syncProvider, (_, _) {});
  await settle();
  return Rig(container, auth, store, prefs, clouds);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('first sign-in uploads what is on the phone', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();

    expect(r.owner, 'uid-1');
    expect(r.cloud('uid-1').docs['tasks~a']?.deleted, isFalse);
    expect(r.store.outboxSize, 0);
  });

  test('another account gets nothing until the person chooses', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.signOut(removeLocalData: false);
    await r.signIn('uid-2');
    await r.sync.syncNow();

    expect(r.state.ownerConflict, isTrue);
    expect(r.owner, 'uid-1');
    expect(r.cloud('uid-2').docs, isEmpty);
  });

  test('replace removes the old data without uploading or deleting it',
      () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.signOut(removeLocalData: false);
    await r.signIn('uid-2');
    await r.sync.resolveOwnerConflict(merge: false);
    await settle();

    expect(r.store.row('tasks', 'a'), isNull);
    expect(r.cloud('uid-2').docs.containsKey('tasks~a'), isFalse);
    expect(r.cloud('uid-1').docs['tasks~a']?.deleted, isFalse);
    expect(r.owner, 'uid-2');
    expect(r.container.read(settingsProvider).onboardingDone, isTrue);
  });

  test('replace keeps the data when the new account cannot be read', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.signOut(removeLocalData: false);
    await r.signIn('uid-2');
    r.cloud('uid-2').failWith =
        const CloudException('Offline.', offline: true);

    await expectLater(r.sync.resolveOwnerConflict(merge: false),
        throwsA(isA<CloudException>()));
    expect(r.store.row('tasks', 'a'), isNotNull);
    expect(r.owner, 'uid-1');
  });

  test('sign-out with removal waits for the sync that is running', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    final gate = Completer<void>();
    r.cloud('uid-1').gate = gate;
    final pass = r.sync.syncNow();
    await settle();
    final signOut = r.sync.signOut(removeLocalData: true);
    await settle();

    expect(r.store.row('tasks', 'a'), isNotNull); // not wiped mid-pass
    gate.complete();
    await pass;
    await signOut;

    expect(r.store.row('tasks', 'a'), isNull);
    expect(r.store.outboxSize, 0);
    expect(r.cloud('uid-1').docs['tasks~a']?.deleted, isFalse);
    expect(r.state.phase, SyncPhase.signedOut);
  });

  test('a failed account deletion puts the cloud copy back', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    r.auth.deleteFailure = const AuthFailure('No connection.');

    await expectLater(r.sync.deleteAccount(password: 'secret1'),
        throwsA(isA<AuthFailure>()));
    await settle();

    expect(r.cloud('uid-1').docs['tasks~a']?.deleted, isFalse);
    expect(r.owner, 'uid-1');
    expect(r.auth.currentUser, isNotNull);
  });

  test('account deletion empties the cloud and keeps the phone data', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.deleteAccount(password: 'secret1');
    await settle();

    expect(r.cloud('uid-1').docs, isEmpty);
    expect(r.store.row('tasks', 'a'), isNotNull);
    expect(r.owner, isNull);
    expect(r.auth.currentUser, isNull);
  });

  test('deleting a second account does not claim the first one\'s data',
      () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.signOut(removeLocalData: false);
    await r.signIn('uid-2');
    await r.sync.deleteAccount(password: 'secret1');
    await settle();

    expect(r.owner, 'uid-1');
    expect(r.store.row('tasks', 'a'), isNotNull);
  });

  test('deleting an account while signed out is reported as a failure',
      () async {
    final r = await makeRig();
    await expectLater(
        r.sync.deleteAccount(), throwsA(isA<AuthFailure>()));
  });

  test('delete all data leaves only deletion markers in the cloud', () async {
    final r = await makeRig();
    r.store.put('tasks', task('a'));
    await r.signIn();
    await r.sync.deleteAllData();
    await settle();

    expect(r.cloud('uid-1').docs['tasks~a']?.deleted, isTrue);
    expect(r.cloud('uid-1').docs['tasks~a']?.payload, isNull);
    expect(r.store.row('tasks', 'a'), isNull);
    expect(r.owner, 'uid-1');
    expect(r.container.read(settingsProvider).onboardingDone, isFalse);
  });

  test('signing in again restores the account\'s settings, not defaults',
      () async {
    final r = await makeRig();
    await r.container.read(settingsProvider.notifier).setName('Asha');
    await r.signIn();
    await r.sync.signOut(removeLocalData: true);
    await settle();
    expect(r.container.read(settingsProvider).name, '');

    await r.signIn();

    expect(r.container.read(settingsProvider).name, 'Asha');
    expect(r.cloud('uid-1').docs['settings~app']?.payload?['name'], 'Asha');
  });

  test('verification email is not sent again during the cooldown', () async {
    final r = await makeRig();
    await r.signIn();
    final verification =
        r.container.read(emailVerificationProvider.notifier);

    await verification.send();
    await verification.send();

    expect(r.auth.verificationSends, 1);
    final s = r.container.read(emailVerificationProvider);
    expect(s.sent, isTrue);
    expect(s.secondsLeft, greaterThan(0));
  });

  test('a send failure is reported, and too many requests backs off',
      () async {
    final r = await makeRig();
    await r.signIn();
    r.auth.sendFailure =
        const AuthFailure('Too many attempts.', code: 'too-many-requests');

    await r.container.read(emailVerificationProvider.notifier).send();

    final s = r.container.read(emailVerificationProvider);
    expect(s.error, 'Too many attempts.');
    expect(s.sent, isFalse);
    expect(s.secondsLeft, kVerifyBackoffSeconds);
  });
}
