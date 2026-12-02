import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/providers.dart';
import '../account/auth_service.dart';
import '../mocks/mocks_provider.dart';
import '../sessions/sessions_provider.dart';
import '../settings/settings_provider.dart';
import '../syllabus/topic_provider.dart';
import '../tasks/tasks_provider.dart';
import '../timer/timer_provider.dart';
import 'settings_sync.dart';
import 'sqlite_sync_store.dart';
import 'sync_engine.dart';
import 'sync_models.dart';

// ── providers ──────────────────────────────────────────────────────────────

/// Replaced in `main()` with the Firebase implementation when the build has
/// Firebase configuration; the default is the "not set up" implementation.
final authServiceProvider =
    Provider<AuthService>((ref) => const UnconfiguredAuthService());

/// Builds the cloud store for a signed-in user. Null when cloud sync is not
/// available in this build.
final cloudStoreFactoryProvider =
    Provider<CloudStore Function(String uid)?>((ref) => null);

final authUserProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authServiceProvider).userChanges(),
);

final localSyncStoreProvider = Provider<LocalSyncStore>(
  (ref) => SqliteSyncStore(ref.watch(databaseProvider)),
);

final syncProvider =
    NotifierProvider<SyncController, SyncState>(SyncController.new);

// ── state ──────────────────────────────────────────────────────────────────

enum SyncPhase { signedOut, idle, syncing, waiting, error }

class SyncState {
  const SyncState({
    this.phase = SyncPhase.signedOut,
    this.lastSyncMs,
    this.message,
    this.pending = 0,
    this.ownerConflict = false,
  });

  final SyncPhase phase;
  final int? lastSyncMs;

  /// Shown under the sync status: why it is waiting or failed.
  final String? message;

  /// Changes saved on this device and not uploaded yet.
  final int pending;

  /// Signed in as a different account than the one this device's data belongs
  /// to. Sync is paused until the person chooses merge or replace.
  final bool ownerConflict;

  SyncState copyWith({
    SyncPhase? phase,
    int? lastSyncMs,
    String? message,
    bool clearMessage = false,
    int? pending,
    bool? ownerConflict,
  }) =>
      SyncState(
        phase: phase ?? this.phase,
        lastSyncMs: lastSyncMs ?? this.lastSyncMs,
        message: clearMessage ? null : (message ?? this.message),
        pending: pending ?? this.pending,
        ownerConflict: ownerConflict ?? this.ownerConflict,
      );
}

/// [SyncPrefs] on SharedPreferences.
class PrefsSyncState implements SyncPrefs {
  PrefsSyncState(this._p);
  final SharedPreferences _p;

  static const _kCursor = 'sync.cursor_micros';
  static const _kLast = 'sync.last_ms';
  static const _kOwner = 'sync.owner_uid';

  @override
  int get cursorMicros => _p.getInt(_kCursor) ?? 0;
  @override
  set cursorMicros(int v) => unawaited(_p.setInt(_kCursor, v));

  @override
  int? get lastSyncMs => _p.getInt(_kLast);
  @override
  set lastSyncMs(int? v) => unawaited(
      v == null ? _p.remove(_kLast) : _p.setInt(_kLast, v));

  @override
  String? get ownerUid => _p.getString(_kOwner);
  @override
  set ownerUid(String? v) => unawaited(
      v == null ? _p.remove(_kOwner) : _p.setString(_kOwner, v));
}

// ── controller ─────────────────────────────────────────────────────────────

/// Owns the sync lifecycle: links an account, runs the engine when it should
/// (sign-in, app resume/pause, pending changes, a slow heartbeat, "Sync now")
/// and exposes status for the UI. Sync problems become [SyncState.message];
/// account operations (delete, replace) report failures by throwing.
///
/// Sync passes and account operations share one queue, so a pass can never
/// upload or write while data is being wiped, replaced or deleted.
class SyncController extends Notifier<SyncState> with WidgetsBindingObserver {
  Timer? _timer;
  bool _disposed = false;
  int _tick = 0;
  String? _uid;

  /// Tail of the queue that serialises sync passes and account operations.
  Future<void> _queue = Future<void>.value();

  /// The pass that is waiting or running, so requests do not pile up.
  Future<void>? _sync;

  SyncPrefs get _sp => PrefsSyncState(ref.read(prefsProvider));

  @override
  SyncState build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      _disposed = true;
      WidgetsBinding.instance.removeObserver(this);
      _timer?.cancel();
    });

    ref.listen<AsyncValue<AuthUser?>>(authUserProvider, (prev, next) {
      if (next.hasValue) Future.microtask(() => _onAuthEvent(next.value));
    });
    final current = ref.read(authUserProvider);
    if (current.hasValue) Future.microtask(() => _onAuthEvent(current.value));

    return SyncState(lastSyncMs: ref.read(prefsProvider).getInt('sync.last_ms'));
  }

  bool get signedIn => _uid != null;

  /// Runs [action] once everything queued before it has finished. [action]
  /// must not await [syncNow] or another queued call: it would wait for itself.
  Future<T> _exclusive<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  void _stop() {
    _uid = null;
    _timer?.cancel();
    _timer = null;
  }

  // ── account lifecycle ────────────────────────────────────────────────────

  Future<void> _onAuthEvent(AuthUser? user) async {
    if (_disposed) return;
    if (user == null) {
      _stop();
      state = SyncState(lastSyncMs: _sp.lastSyncMs);
      return;
    }
    try {
      if (await _exclusive(() => _onSignedIn(user))) await syncNow();
    } catch (_) {
      if (_disposed) return;
      state = state.copyWith(
        phase: SyncPhase.error,
        message: 'Could not start sync. Close and reopen the app.',
      );
    }
  }

  /// True when a first sync should follow.
  Future<bool> _onSignedIn(AuthUser user) async {
    // The event may be out of date by the time its turn comes.
    if (_disposed ||
        ref.read(authServiceProvider).currentUser?.uid != user.uid) {
      return false;
    }
    if (_uid == user.uid && _timer != null) return false;
    _uid = user.uid;

    final owner = _sp.ownerUid;
    if (owner != null && owner != user.uid) {
      // Another account's data lives on this device. Never merge silently.
      state = state.copyWith(phase: SyncPhase.idle, ownerConflict: true);
      return false;
    }
    if (owner == null) await _linkDevice(user.uid);
    if (_disposed) return false;
    state = state.copyWith(phase: SyncPhase.idle, ownerConflict: false);
    _startTimer();
    return true;
  }

  /// First link of this device's data to an account: queue everything for
  /// upload (records are merged with the cloud copy by the normal
  /// last-writer-wins rules; the account's own settings win if it has any).
  Future<void> _linkDevice(String uid) async {
    _sp.cursorMicros = 0;
    await ref.read(localSyncStoreProvider).enqueueAll(dropDeletes: true);
    await SettingsSync(ref).prepareForLink();
    _sp.ownerUid = uid;
  }

  /// The person's answer to "this device has another account's data".
  /// [merge] keeps it and uploads it to the new account; otherwise it is
  /// replaced by the new account's cloud data. Throws [CloudException] without
  /// removing anything if that account cannot be read.
  Future<void> resolveOwnerConflict({required bool merge}) async {
    final resolved = await _exclusive(() async {
      final uid = _uid;
      final factory = ref.read(cloudStoreFactoryProvider);
      if (uid == null || factory == null || !state.ownerConflict) return false;
      if (merge) {
        await _linkDevice(uid);
      } else {
        // Do not empty the phone unless the replacement can actually be read.
        await factory(uid).changesSince(0);
        await _wipeLocal(keepDevicePrefs: true);
        _sp.ownerUid = uid;
      }
      state = state.copyWith(ownerConflict: false, phase: SyncPhase.idle);
      _startTimer();
      return true;
    });
    if (resolved) await syncNow();
  }

  /// Changes that exist only on this device.
  Future<int> localChangeCount() async =>
      await ref.read(localSyncStoreProvider).pendingCount() +
      (SettingsSync(ref).dirty ? 1 : 0);

  /// Tries to upload first, then reports what would be lost by removing the
  /// local data now.
  Future<int> unsyncedCount() async {
    await syncNow();
    return localChangeCount();
  }

  Future<void> signOut({required bool removeLocalData}) => _exclusive(() async {
        await ref.read(authServiceProvider).signOut();
        _stop();
        if (removeLocalData) await _wipeLocal(keepDevicePrefs: true);
        state = SyncState(lastSyncMs: _sp.lastSyncMs);
      });

  /// Deletes the cloud copy and the account. Data on this device stays and
  /// becomes ordinary guest data. Throws [AuthFailure] / [CloudException];
  /// the account then still exists and the cloud copy is uploaded again.
  Future<void> deleteAccount({String? password}) async {
    try {
      await _exclusive(() async {
        final auth = ref.read(authServiceProvider);
        final uid = auth.currentUser?.uid;
        final factory = ref.read(cloudStoreFactoryProvider);
        if (uid == null || factory == null) {
          throw const AuthFailure('You are not signed in.');
        }
        await auth.reauthenticate(password: password); // before touching data
        // False when this device holds another account's data: that data and
        // its ownership marker must be left exactly as they are.
        final linked = _sp.ownerUid == uid;
        if (linked) {
          await _runSync(); // fetch what other phones added, so it is kept
          // Queued before deleting: if this stops half way (or the app is
          // killed), the next sync restores the cloud copy from this device.
          await _requeueEverything();
        }
        await factory(uid).deleteAll();
        await auth.deleteAccount();
        _stop();
        if (linked) {
          _sp.ownerUid = null;
          _sp.cursorMicros = 0;
          _sp.lastSyncMs = null;
        }
        state = SyncState(lastSyncMs: _sp.lastSyncMs);
      });
    } catch (_) {
      unawaited(syncNow());
      rethrow;
    }
  }

  Future<void> _requeueEverything() async {
    _sp.cursorMicros = 0;
    await ref.read(localSyncStoreProvider).enqueueAll(dropDeletes: false);
    if (ref.read(settingsProvider).onboardingDone) {
      await SettingsSync(ref).markDirty();
    }
  }

  /// Settings > Delete all data. Signed in: turns every cloud record into an
  /// empty deletion marker first, so other phones remove their copies too (if
  /// that fails nothing local is removed), then wipes this device. If the
  /// device holds another account's data, only the device is wiped and the
  /// current account is signed out.
  Future<void> deleteAllData() => _exclusive(() async {
        final auth = ref.read(authServiceProvider);
        final uid = auth.currentUser?.uid;
        final factory = ref.read(cloudStoreFactoryProvider);
        var keepLink = false;
        if (uid != null && factory != null) {
          final owner = _sp.ownerUid;
          if (owner == null || owner == uid) {
            await factory(uid)
                .eraseAll(deletedAtMs: DateTime.now().millisecondsSinceEpoch);
            keepLink = true;
          } else {
            await auth.signOut();
            _stop();
          }
        }
        await _wipeLocal(keepDevicePrefs: false);
        if (keepLink) {
          _sp.ownerUid = uid;
        } else {
          state = const SyncState();
        }
      });

  /// [keepDevicePrefs] (account changes): finished onboarding, theme and the
  /// reminder belong to the phone, not to the account, and stay.
  Future<void> _wipeLocal({required bool keepDevicePrefs}) async {
    // First, so an interrupted wipe can never leave a cursor that would skip
    // downloading the data again.
    _sp.cursorMicros = 0;
    // A running session belongs to the data being removed.
    if (ref.read(timerProvider).isActive) {
      await ref.read(timerProvider.notifier).clear();
    }
    await ref.read(localSyncStoreProvider).wipe();
    await ref
        .read(settingsProvider.notifier)
        .resetAll(keepDevicePrefs: keepDevicePrefs); // clears sync keys too
    await _reloadData();
  }

  // ── syncing ──────────────────────────────────────────────────────────────

  Future<void> syncNow() =>
      _sync ??= _exclusive(_runSync).whenComplete(() => _sync = null);

  /// One pass. Only ever called from inside the queue.
  Future<void> _runSync() async {
    if (_disposed) return;
    final uid = _uid;
    final factory = ref.read(cloudStoreFactoryProvider);
    if (uid == null || factory == null || state.ownerConflict) return;
    // Never move data unless the account signed in right now is the one this
    // device's data is linked to.
    if (_sp.ownerUid != uid ||
        ref.read(authServiceProvider).currentUser?.uid != uid) {
      return;
    }
    state = state.copyWith(phase: SyncPhase.syncing, clearMessage: true);
    final store = ref.read(localSyncStoreProvider);
    try {
      final engine = SyncEngine(
        store: store,
        cloud: factory(uid),
        prefs: _sp,
        settings: SettingsSync(ref),
      );
      final report = await engine.run();
      if (report.changedLocalData) await _reloadData();
      final pending = await store.pendingCount();
      // Signed out or switched while this pass ran: keep the newer status.
      if (_disposed || _uid != uid) return;
      state = state.copyWith(
        phase: SyncPhase.idle,
        lastSyncMs: _sp.lastSyncMs,
        pending: pending,
        clearMessage: true,
      );
    } on CloudException catch (e) {
      await _fail(uid,
          e.offline ? SyncPhase.waiting : SyncPhase.error, e.message, store);
    } catch (_) {
      await _fail(
          uid, SyncPhase.error, 'Sync hit a problem and will retry.', store);
    }
  }

  Future<void> _fail(
      String uid, SyncPhase phase, String message, LocalSyncStore store) async {
    int? pending; // null keeps the count already shown
    try {
      pending = await store.pendingCount();
    } catch (_) {
      // The count is cosmetic.
    }
    if (_disposed || _uid != uid) return;
    state = state.copyWith(phase: phase, message: message, pending: pending);
  }

  Future<void> _reloadData() async {
    await ref.read(sessionsProvider.notifier).reload();
    await ref.read(mocksProvider.notifier).reload();
    await ref.read(tasksProvider.notifier).reload();
    await ref.read(topicProgressProvider.notifier).reload();
  }

  // ── triggers ─────────────────────────────────────────────────────────────

  void _startTimer() {
    _timer?.cancel();
    _tick = 0;
    _timer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (_uid == null || _sync != null || state.ownerConflict) return;
      _tick++;
      final hasPending =
          await ref.read(localSyncStoreProvider).pendingCount() > 0 ||
              SettingsSync(ref).dirty;
      // Upload soon after a change; otherwise check for other devices'
      // changes every five minutes to stay well inside the free read quota.
      if (hasPending || _tick % 10 == 0) await syncNow();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_uid == null) return;
    if (state == AppLifecycleState.resumed ||
        state == AppLifecycleState.paused) {
      unawaited(syncNow());
    }
  }
}
