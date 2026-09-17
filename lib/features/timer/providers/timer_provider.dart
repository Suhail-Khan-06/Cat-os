import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/app_globals.dart';
import '../../../core/services/timer_notification_service.dart';
import 'stop_sheet_request_provider.dart';

class TimerState {
  final bool isRunning;
  final bool isPaused;
  final int elapsedSeconds;
  final int sessionGoalSeconds;
  final CatSubject? selectedSubject;
  final DateTime? startedAt;

  const TimerState({
    required this.isRunning,
    required this.isPaused,
    required this.elapsedSeconds,
    required this.sessionGoalSeconds,
    required this.selectedSubject,
    required this.startedAt,
  });

  factory TimerState.initial() {
    return const TimerState(
      isRunning: false,
      isPaused: false,
      elapsedSeconds: 0,
      sessionGoalSeconds: 45 * 60,
      selectedSubject: null,
      startedAt: null,
    );
  }

  TimerState copyWith({
    bool? isRunning,
    bool? isPaused,
    int? elapsedSeconds,
    int? sessionGoalSeconds,
    CatSubject? selectedSubject,
    DateTime? startedAt,
  }) {
    return TimerState(
      isRunning: isRunning ?? this.isRunning,
      isPaused: isPaused ?? this.isPaused,
      elapsedSeconds: elapsedSeconds ?? this.elapsedSeconds,
      sessionGoalSeconds: sessionGoalSeconds ?? this.sessionGoalSeconds,
      selectedSubject: selectedSubject ?? this.selectedSubject,
      startedAt: startedAt ?? this.startedAt,
    );
  }
}

class TimerNotifier extends StateNotifier<TimerState>
    with WidgetsBindingObserver {
  TimerNotifier() : super(TimerState.initial()) {
    WidgetsBinding.instance.addObserver(this);
  }

  DateTime? get startedAt => state.startedAt;
  Timer? _timer;

  // ── Wall-clock elapsed tracking ────────────────────────────────────────
  // The old approach incremented elapsedSeconds by 1 on every Timer.periodic
  // tick, then ALSO added the full backgrounded-to-resumed wall-clock gap on
  // resume. Dart's periodic timers keep firing for a while after the app is
  // backgrounded, so those two mechanisms overlapped and double-counted --
  // the in-app clock jumped ahead of the notification's Chronometer, which
  // is anchored to a real timestamp and can't drift. Now the tick only reads
  // the wall clock; there is exactly one source of truth and the two
  // displays always agree.
  int _accumulatedSeconds = 0; // completed run segments, before this one
  DateTime? _segmentStartedAt; // wall clock at the start of the current run

  int get _computedElapsed => _segmentStartedAt == null
      ? _accumulatedSeconds
      : _accumulatedSeconds +
          DateTime.now().difference(_segmentStartedAt!).inSeconds;

  void _startTicking() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(elapsedSeconds: _computedElapsed);
    });
  }

  void selectSubject(CatSubject subject) {
    state = state.copyWith(selectedSubject: subject);
  }

  void start(int goalSeconds) {
    if (state.isRunning) return;
    if (state.selectedSubject == null) return;

    _timer?.cancel();

    final startedAt = DateTime.now();
    _accumulatedSeconds = 0;
    _segmentStartedAt = startedAt;

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
      elapsedSeconds: 0,
      startedAt: startedAt,
      sessionGoalSeconds: goalSeconds,
    );

    _startTicking();

    // Show the persistent active-timer notification with live Chronometer.
    unawaited(TimerNotificationService().showRunning(
      subjectLabel: state.selectedSubject!.fullName,
      startedAt: startedAt,
    ));
  }

  void pause() {
    if (!state.isRunning) return;

    _timer?.cancel();

    // Bank the current segment before stopping the clock.
    _accumulatedSeconds = _computedElapsed;
    _segmentStartedAt = null;

    state = state.copyWith(
      isRunning: false,
      isPaused: true,
      elapsedSeconds: _accumulatedSeconds,
    );

    // Switch to the paused variant (static elapsed time, Resume + End actions).
    unawaited(TimerNotificationService().showPaused(
      subjectLabel: state.selectedSubject?.fullName ?? '',
      elapsedSeconds: _accumulatedSeconds,
    ));
  }

  void resume() {
    if (!state.isPaused) return;

    _segmentStartedAt = DateTime.now();
    state = state.copyWith(isRunning: true, isPaused: false);

    _startTicking();

    // Recompute the Chronometer anchor so the notification counter continues
    // from the correct elapsed value, not from zero. Android's Chronometer
    // counts forward from `when`, so `when = now - elapsed` gives a clock
    // that reads the right number regardless of when it resumes.
    unawaited(TimerNotificationService().showRunning(
      subjectLabel: state.selectedSubject?.fullName ?? '',
      startedAt: DateTime.now().subtract(
        Duration(seconds: _accumulatedSeconds),
      ),
    ));
  }

  void stop() {
    _timer?.cancel();
    _accumulatedSeconds = 0;
    _segmentStartedAt = null;
    state = TimerState.initial();
    // Remove the persistent notification once the session is saved/discarded.
    unawaited(TimerNotificationService().cancel());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // `this.state` throughout, to disambiguate from the lifecycle parameter.
    if (state == AppLifecycleState.resumed) {
      // Elapsed time needs no correction any more -- it is derived from the
      // wall clock on every read, so a backgrounded stretch is already
      // accounted for. Just push the current value into state so the UI
      // doesn't wait up to a second for the next tick.
      if (this.state.isRunning || this.state.isPaused) {
        this.state = this.state.copyWith(elapsedSeconds: _computedElapsed);
      }

      // Re-post the notification. If anything removed it while we were
      // backgrounded, this is what brings it back.
      if (this.state.isRunning || this.state.isPaused) {
        unawaited(TimerNotificationService().refresh(
          subjectLabel: this.state.selectedSubject?.fullName ?? '',
          isRunning: this.state.isRunning,
          isPaused: this.state.isPaused,
          elapsedSeconds: _computedElapsed,
        ));
      }
    }

    if (state == AppLifecycleState.paused) {
      // Make sure what is on screen when the app goes away matches what the
      // notification's Chronometer will show while it is away.
      if (this.state.isRunning || this.state.isPaused) {
        this.state = this.state.copyWith(elapsedSeconds: _computedElapsed);
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }
}

final timerProvider = StateNotifierProvider<TimerNotifier, TimerState>(
  (ref) => TimerNotifier(),
);

// ─── Notification action routing ──────────────────────────────────────────────
// Called from BrutalCoachService.init() as the onDidReceiveNotificationResponse
// callback. Every action button on the active-timer notification uses
// showsUserInterface: true, which brings the app to the foreground before
// this fires -- so `appProviderContainer` is always the live container and
// this always runs on the main isolate, never in a background isolate.
// That sidesteps the usual "can't safely touch app state from a background
// notification callback" problem entirely.
void handleTimerNotificationResponse(NotificationResponse response) {
  switch (response.actionId) {
    case 'timer_pause':
      appProviderContainer.read(timerProvider.notifier).pause();
      break;

    case 'timer_resume':
      appProviderContainer.read(timerProvider.notifier).resume();
      break;

    case 'timer_end':
      // Pause the clock first -- it shouldn't keep running while the save
      // sheet is deciding what to do, same as when End is tapped in-app.
      final notifier = appProviderContainer.read(timerProvider.notifier);
      if (appProviderContainer.read(timerProvider).isRunning) {
        notifier.pause();
      }
      // Signal TimerScreen to open the stop sheet. TimerScreen watches this
      // flag and resets it to false immediately after opening the sheet,
      // so it can't trigger twice. See stop_sheet_request_provider.dart.
      appProviderContainer.read(stopSheetRequestProvider.notifier).state =
          true;
      break;

    default:
      // Plain notification body tap (not an action button) -- just opens
      // the app, nothing else needed.
      break;
  }
}
