import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/constants.dart';

/// The in-flight focus session. Pure value type: all time maths is done from
/// timestamps (never by counting ticks), so the elapsed time stays correct
/// across backgrounding, screen lock, phone calls and process death.
///
///   elapsed = bankedMs + (running ? now - segmentStartMs : 0)
///
/// [bankedMs] is the focus time already accumulated before the current
/// running segment; [segmentStartMs] is null while paused.
@immutable
class ActiveSession {
  const ActiveSession({
    required this.id,
    required this.subject,
    required this.goalSeconds,
    required this.startedAtMs,
    required this.bankedMs,
    required this.segmentStartMs,
  });

  /// Also used as the id of the saved session row, which makes saving
  /// idempotent if the app dies between "write session" and "clear timer".
  final String id;
  final CatSubject subject;

  /// 0 = no goal (open stopwatch).
  final int goalSeconds;
  final int startedAtMs;
  final int bankedMs;
  final int? segmentStartMs;

  bool get isRunning => segmentStartMs != null;
  bool get isPaused => segmentStartMs == null;
  DateTime get startedAt => DateTime.fromMillisecondsSinceEpoch(startedAtMs);

  factory ActiveSession.start({
    required String id,
    required CatSubject subject,
    required int goalSeconds,
    required int nowMs,
  }) =>
      ActiveSession(
        id: id,
        subject: subject,
        goalSeconds: goalSeconds,
        startedAtMs: nowMs,
        bankedMs: 0,
        segmentStartMs: nowMs,
      );

  /// Focus milliseconds at [nowMs]. Never negative, even if the device clock
  /// was moved backwards while the session was running.
  int elapsedMs(int nowMs) {
    final seg = segmentStartMs;
    if (seg == null) return bankedMs;
    final running = nowMs - seg;
    return bankedMs + (running < 0 ? 0 : running);
  }

  int elapsedSeconds(int nowMs) => elapsedMs(nowMs) ~/ 1000;

  ActiveSession pause(int nowMs) {
    if (isPaused) return this;
    return ActiveSession(
      id: id,
      subject: subject,
      goalSeconds: goalSeconds,
      startedAtMs: startedAtMs,
      bankedMs: elapsedMs(nowMs),
      segmentStartMs: null,
    );
  }

  ActiveSession resume(int nowMs) {
    if (isRunning) return this;
    return ActiveSession(
      id: id,
      subject: subject,
      goalSeconds: goalSeconds,
      startedAtMs: startedAtMs,
      bankedMs: bankedMs,
      segmentStartMs: nowMs,
    );
  }

  String encode() => jsonEncode({
        'id': id,
        'subject': subject.id,
        'goal': goalSeconds,
        'started': startedAtMs,
        'banked': bankedMs,
        'segment': segmentStartMs,
      });

  /// Returns null for anything that is not a valid persisted session.
  static ActiveSession? tryDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final id = m['id'];
      final goal = m['goal'];
      final started = m['started'];
      final banked = m['banked'];
      final segment = m['segment'];
      if (id is! String || id.isEmpty) return null;
      if (goal is! int || goal < 0) return null;
      if (started is! int || banked is! int || banked < 0) return null;
      if (segment != null && segment is! int) return null;
      return ActiveSession(
        id: id,
        subject: CatSubject.fromId(m['subject'] as String?),
        goalSeconds: goal,
        startedAtMs: started,
        bankedMs: banked,
        segmentStartMs: segment as int?,
      );
    } catch (_) {
      return null;
    }
  }
}
