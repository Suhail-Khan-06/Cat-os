import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
    _restoreIfRunning();
  }

  // ── Persistence keys ───────────────────────────────────────────────────────
  static const _kIsActive = 'timer_is_active';
  static const _kIsPaused = 'timer_is_paused';
  static const _kSubject = 'timer_subject';
  static const _kGoal = 'timer_goal';
  static const _kStartedAt = 'timer_started_at';
  static const _kAccumulated = 'timer_accumulated';

  // ── Wall-clock elapsed tracking ────────────────────────────────────────────
  int _accumulatedSeconds = 0;
  DateTime? _segmentStartedAt;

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

  Timer? _timer;

  // ── Restore persisted timer on cold launch ─────────────────────────────────
  Future<void> _restoreIfRunning() async {
    final prefs = await SharedPreferences.getInstance();
    final isActive = prefs.getBool(_kIsActive) ?? false;
    if (!isActive) return;

    final isPaused = prefs.getBool(_kIsPaused) ?? false;
    final subjectName = prefs.getString(_kSubject);
    final goalSeconds = prefs.getInt(_kGoal) ?? 45 * 60;
    final startedAtMs = prefs.getInt(_kStartedAt);
    final accumulated = prefs.getInt(_kAccumulated) ?? 0;

    if (subjectName == null || startedAtMs == null) return;

    final subject = CatSubject.values.firstWhere(
      (s) => s.shortName == subjectName,
      orElse: () => CatSubject.quantitative,
    );

    _accumulatedSeconds = accumulated;

    final startedAt = DateTime.fromMillisecondsSinceEpoch(startedAtMs);

    if (!isPaused) {
      // App was killed while running — compute how long it was gone and
      // bank those seconds so the clock resumes at the right value.
      final segmentStartMs = startedAtMs + (accumulated * 1000);
      final goneSeconds = DateTime.now()
          .difference(DateTime.fromMillisecondsSinceEpoch(segmentStartMs))
          .inSeconds;
      _accumulatedSeconds = accumulated + goneSeconds;
      _segmentStartedAt = DateTime.now();
    }

    state = state.copyWith(
      isRunning: !isPaused,
      isPaused: isPaused,
      selectedSubject: subject,
      sessionGoalSeconds: goalSeconds,
      startedAt: startedAt,
      elapsedSeconds: _computedElapsed,
    );

    if (!isPaused) {
      _startTicking();
      // Re-post the notification so the shade shows the correct state after
      // the app was killed and relaunched. Anchor to computed elapsed so
      // the Chronometer reflects actual study time, not time since kill.
      unawaited(TimerNotificationService().showRunning(
        subjectLabel: subject.fullName,
        startedAt: DateTime.now().subtract(
          Duration(seconds: _accumulatedSeconds),
        ),
      ));
    } else {
      unawaited(TimerNotificationService().showPaused(
        subjectLabel: subject.fullName,
        elapsedSeconds: _accumulatedSeconds,
      ));
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    final s = state;
    if (!s.isRunning && !s.isPaused) {
      await _clearPersistedState();
      return;
    }
    await prefs.setBool(_kIsActive, true);
    await prefs.setBool(_kIsPaused, s.isPaused);
    await prefs.setString(_kSubject, s.selectedSubject?.shortName ?? '');
    await prefs.setInt(_kGoal, s.sessionGoalSeconds);
    await prefs.setInt(
        _kStartedAt, (s.startedAt ?? DateTime.now()).millisecondsSinceEpoch);
    await prefs.setInt(_kAccumulated, _accumulatedSeconds);
  }

  Future<void> _clearPersistedState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kIsActive);
    await prefs.remove(_kIsPaused);
    await prefs.remove(_kSubject);
    await prefs.remove(_kGoal);
    await prefs.remove(_kStartedAt);
    await prefs.remove(_kAccumulated);
  }

  // ── Timer controls ─────────────────────────────────────────────────────────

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

    unawaited(TimerNotificationService().showRunning(
      subjectLabel: state.selectedSubject!.fullName,
      startedAt: startedAt,
    ));

    unawaited(_persist());
  }

  void pause() {
    if (!state.isRunning) return;

    _timer?.cancel();

    _accumulatedSeconds = _computedElapsed;
    _segmentStartedAt = null;

    state = state.copyWith(
      isRunning: false,
      isPaused: true,
      elapsedSeconds: _accumulatedSeconds,
    );

    unawaited(TimerNotificationService().showPaused(
      subjectLabel: state.selectedSubject?.fullName ?? '',
      elapsedSeconds: _accumulatedSeconds,
    ));

    unawaited(_persist());
  }

  void resume() {
    if (!state.isPaused) return;

    _segmentStartedAt = DateTime.now();
    state = state.copyWith(isRunning: true, isPaused: false);

    _startTicking();

    unawaited(TimerNotificationService().showRunning(
      subjectLabel: state.selectedSubject?.fullName ?? '',
      startedAt: DateTime.now().subtract(
        Duration(seconds: _accumulatedSeconds),
      ),
    ));

    unawaited(_persist());
  }

  void stop() {
    _timer?.cancel();
    _accumulatedSeconds = 0;
    _segmentStartedAt = null;
    state = TimerState.initial();
    unawaited(TimerNotificationService().cancel());
    unawaited(_persist());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (this.state.isRunning || this.state.isPaused) {
        this.state = this.state.copyWith(elapsedSeconds: _computedElapsed);
      }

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
      if (this.state.isRunning || this.state.isPaused) {
        this.state = this.state.copyWith(elapsedSeconds: _computedElapsed);
        unawaited(_persist());
      }
    }

    // detached fires when Android is about to kill the process (swipe from
    // recents, battery optimiser). If no timer is running at that point,
    // clear the persisted active flag so _restoreIfRunning() doesn't re-post
    // the notification on next cold launch. If one IS running we leave the
    // persisted state intact so the timer restores correctly.
    if (state == AppLifecycleState.detached) {
      if (!this.state.isRunning && !this.state.isPaused) {
        unawaited(_clearPersistedState());
        unawaited(TimerNotificationService().cancel());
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
void handleTimerNotificationResponse(NotificationResponse response) {
  switch (response.actionId) {
    case 'timer_pause':
      appProviderContainer.read(timerProvider.notifier).pause();
      break;

    case 'timer_resume':
      appProviderContainer.read(timerProvider.notifier).resume();
      break;

    case 'timer_end':
      final notifier = appProviderContainer.read(timerProvider.notifier);
      if (appProviderContainer.read(timerProvider).isRunning) {
        notifier.pause();
      }
      appProviderContainer.read(stopSheetRequestProvider.notifier).state = true;
      break;

    default:
      break;
  }
}
