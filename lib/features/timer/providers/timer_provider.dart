import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';

class TimerState {
  final bool isRunning;
  final bool isPaused;
  final int elapsedSeconds;
  final int
      sessionGoalSeconds; // Added to track the specific goal for this session
  final CatSubject selectedSubject;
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
    return TimerState(
      isRunning: false,
      isPaused: false,
      elapsedSeconds: 0,
      sessionGoalSeconds: 45 * 60, // Default to 45 minutes
      selectedSubject: CatSubject.values.first,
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
  DateTime? _backgroundedAt;

  void selectSubject(CatSubject subject) {
    state = state.copyWith(
      selectedSubject: subject,
    );
  }

  // Now requires the goal to be passed in when starting
  void start(int goalSeconds) {
    if (state.isRunning) return;

    _timer?.cancel();

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
      startedAt: DateTime.now(),
      sessionGoalSeconds: goalSeconds, // Locks the goal to the active session
    );

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        state = state.copyWith(
          elapsedSeconds: state.elapsedSeconds + 1,
        );
      },
    );
  }

  void pause() {
    if (!state.isRunning) return;

    _timer?.cancel();

    state = state.copyWith(
      isRunning: false,
      isPaused: true,
    );
  }

  void resume() {
    if (!state.isPaused) return;

    state = state.copyWith(
      isRunning: true,
      isPaused: false,
    );

    _timer = Timer.periodic(
      const Duration(seconds: 1),
      (_) {
        state = state.copyWith(
          elapsedSeconds: state.elapsedSeconds + 1,
        );
      },
    );
  }

  void stop() {
    _timer?.cancel();

    state = TimerState.initial();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState appState) {
    if (appState == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
    }

    if (appState == AppLifecycleState.resumed && _backgroundedAt != null) {
      if (state.isRunning) {
        final missedSeconds =
            DateTime.now().difference(_backgroundedAt!).inSeconds;

        state = state.copyWith(
          elapsedSeconds: state.elapsedSeconds + missedSeconds,
        );
      }

      _backgroundedAt = null;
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
