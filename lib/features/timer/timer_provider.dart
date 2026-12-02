import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants.dart';
import '../../core/ids.dart';
import '../../core/notifications/notification_service.dart';
import '../../core/providers.dart';
import 'active_session.dart';

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService(),
);

/// Incremented when the "Finish" button on the notification is tapped. The
/// shell switches to the Focus tab and the Focus screen opens its finish
/// sheet in response.
final finishRequestProvider =
    NotifierProvider<FinishRequestNotifier, int>(FinishRequestNotifier.new);

class FinishRequestNotifier extends Notifier<int> {
  @override
  int build() => 0;
  void request() => state++;
}

class TimerState {
  const TimerState(this.session);
  final ActiveSession? session;

  bool get isActive => session != null;
  bool get isRunning => session?.isRunning ?? false;
  bool get isPaused => session?.isPaused ?? false;
}

final timerProvider =
    NotifierProvider<TimerNotifier, TimerState>(TimerNotifier.new);

/// Owns the active session: persists it on every change (a single JSON
/// preference, written atomically), mirrors it to the ongoing notification,
/// and re-syncs when the app returns to the foreground.
class TimerNotifier extends Notifier<TimerState> with WidgetsBindingObserver {
  static const _kActive = 'timer.active_session';

  SharedPreferences get _prefs => ref.read(prefsProvider);
  NotificationService get _notifications =>
      ref.read(notificationServiceProvider);

  static int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  @override
  TimerState build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));

    final raw = _prefs.getString(_kActive);
    final restored = ActiveSession.tryDecode(raw);
    if (raw != null && restored == null) {
      // Corrupt value: drop it rather than crash on every launch.
      unawaited(_prefs.remove(_kActive));
    }
    return TimerState(restored);
  }

  ActiveSession? get _session => state.session;

  Future<void> _save(ActiveSession? s) async {
    state = TimerState(s);
    if (s == null) {
      await _prefs.remove(_kActive);
    } else {
      await _prefs.setString(_kActive, s.encode());
    }
  }

  /// Re-posts the ongoing notification for the current state. Called once at
  /// launch and whenever the app is resumed, so a dismissed or lost
  /// notification (Android 14 lets users swipe ongoing ones) comes back.
  Future<void> syncNotification() async {
    final s = _session;
    if (s == null) {
      await _notifications.cancelTimer();
      return;
    }
    final elapsed = s.elapsedSeconds(_nowMs());
    if (s.isRunning) {
      await _notifications.showTimerRunning(
        subjectLabel: s.subject.fullName,
        elapsedSeconds: elapsed,
      );
    } else {
      await _notifications.showTimerPaused(
        subjectLabel: s.subject.fullName,
        elapsedSeconds: elapsed,
      );
    }
  }

  Future<void> start({
    required CatSubject subject,
    required int goalSeconds,
  }) async {
    if (state.isActive) return; // repeated taps / already running
    // Ask in context (first session), without blocking the timer.
    unawaited(_notifications.requestPermission().then((_) => syncNotification()));
    await _save(ActiveSession.start(
      id: newId(),
      subject: subject,
      goalSeconds: goalSeconds,
      nowMs: _nowMs(),
    ));
    await syncNotification();
  }

  Future<void> pause() async {
    final s = _session;
    if (s == null || s.isPaused) return;
    await _save(s.pause(_nowMs()));
    await syncNotification();
  }

  Future<void> resume() async {
    final s = _session;
    if (s == null || s.isRunning) return;
    await _save(s.resume(_nowMs()));
    await syncNotification();
  }

  /// Drops the active session (after it was saved, or when discarding).
  Future<void> clear() async {
    await _save(null);
    await _notifications.cancelTimer();
  }

  /// Handles Pause / Resume / Finish taps on the notification.
  Future<void> handleNotificationAction(String actionId) async {
    switch (actionId) {
      case kActionPause:
        await pause();
        break;
      case kActionResume:
        await resume();
        break;
      case kActionEnd:
        if (!state.isActive) return;
        await pause(); // freeze the clock while the finish sheet is open
        ref.read(finishRequestProvider.notifier).request();
        break;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `state` is the app lifecycle here; the timer's own state is this.state.
    if (state == AppLifecycleState.resumed && this.state.isActive) {
      unawaited(syncNotification());
    }
  }
}

/// Elapsed focus seconds of the active session, ticking once per second while
/// running. Only widgets that watch this rebuild each second (the clock), not
/// the whole screen. Ticks are aligned to the elapsed-time boundary so the
/// display never skips or repeats a second.
final elapsedSecondsProvider = StreamProvider.autoDispose<int>((ref) async* {
  final session = ref.watch(timerProvider).session;
  if (session == null) {
    yield 0;
    return;
  }
  while (true) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ms = session.elapsedMs(nowMs);
    yield ms ~/ 1000;
    if (!session.isRunning) return;
    await Future<void>.delayed(Duration(milliseconds: 1000 - (ms % 1000) + 5));
  }
});

// ── Last-used Focus setup (subject + goal), remembered between sessions ──

typedef FocusSetup = ({CatSubject subject, int goalMinutes});

final focusSetupProvider =
    NotifierProvider<FocusSetupNotifier, FocusSetup>(FocusSetupNotifier.new);

class FocusSetupNotifier extends Notifier<FocusSetup> {
  static const _kSubject = 'focus.subject';
  static const _kGoal = 'focus.goal_min';

  @override
  FocusSetup build() {
    final p = ref.read(prefsProvider);
    final goal = p.getInt(_kGoal);
    return (
      subject: CatSubject.fromId(p.getString(_kSubject) ?? CatSubject.qa.id),
      goalMinutes: goal != null && kGoalPresetMinutes.contains(goal) ? goal : 45,
    );
  }

  void setSubject(CatSubject s) {
    state = (subject: s, goalMinutes: state.goalMinutes);
    ref.read(prefsProvider).setString(_kSubject, s.id);
  }

  void setGoalMinutes(int minutes) {
    state = (subject: state.subject, goalMinutes: minutes);
    ref.read(prefsProvider).setInt(_kGoal, minutes);
  }
}
