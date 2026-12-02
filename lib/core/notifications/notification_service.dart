import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../time/day_utils.dart';

/// Action ids on the ongoing timer notification.
const String kActionPause = 'timer_pause';
const String kActionResume = 'timer_resume';
const String kActionEnd = 'timer_end';

const int _timerNotificationId = 7001;
const int _reminderFirstId = 100;

/// How many days ahead reminders are scheduled. They are re-planned every
/// time the app opens, closes a session, or settings change.
const int kReminderHorizonDays = 14;

const String _timerChannelId = 'active_session';
const String _reminderChannelId = 'study_reminder';
const String _statusIcon = '@drawable/ic_stat_notify';

/// Accent used by the system to tint the notification (the app's yellow).
const Color _notificationColor = Color(0xFFFFD93D);

/// Thin wrapper over flutter_local_notifications.
///
/// Design constraints (all chosen to stay inside Google Play policy and to
/// keep battery use negligible):
///  * No exact alarms and no battery-optimisation exemptions. Reminders use
///    `inexactAllowWhileIdle`; they may fire a few minutes late.
///  * No permission dialog at app start. The notification permission is only
///    requested in context (starting a session / enabling the reminder).
///  * Every call is best-effort: a notification failure never breaks the
///    timer or the UI.
class NotificationService {
  NotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  void Function(String actionId)? _onAction;

  Future<void> init({required void Function(String actionId) onAction}) async {
    _onAction = onAction;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings(_statusIcon),
        ),
        onDidReceiveNotificationResponse: (response) {
          final id = response.actionId;
          if (id != null && id.isNotEmpty) _onAction?.call(id);
        },
      );
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _timerChannelId,
        'Active study session',
        description: 'Shows the running focus timer.',
        importance: Importance.low,
        playSound: false,
        enableVibration: false,
        showBadge: false,
      ));
      await android?.createNotificationChannel(const AndroidNotificationChannel(
        _reminderChannelId,
        'Daily study reminder',
        description: 'One gentle reminder per day, at the time you choose.',
        importance: Importance.defaultImportance,
      ));
      _ready = true;
    } catch (e) {
      _log('init failed: $e');
    }
  }

  /// If the app was cold-started by tapping a timer-notification action,
  /// returns that action id so the caller can apply it once state is restored.
  Future<String?> launchActionId() async {
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp ?? false) {
        final id = details?.notificationResponse?.actionId;
        if (id != null && id.isNotEmpty) return id;
      }
    } catch (e) {
      _log('launch details failed: $e');
    }
    return null;
  }

  /// Asks for POST_NOTIFICATIONS (Android 13+). Returns whether notifications
  /// are allowed. Safe to call repeatedly.
  Future<bool> requestPermission() async {
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (android == null) return true;
      final enabled = await android.areNotificationsEnabled() ?? false;
      if (enabled) return true;
      return await android.requestNotificationsPermission() ?? false;
    } catch (e) {
      _log('permission request failed: $e');
      return false;
    }
  }

  // ── Ongoing timer notification ──────────────────────────────────────────

  /// [elapsedSeconds] is the focus time so far; the system chronometer is
  /// anchored to it, so the notification keeps counting accurately without
  /// the app process being alive.
  Future<void> showTimerRunning({
    required String subjectLabel,
    required int elapsedSeconds,
  }) async {
    if (!_ready) return;
    final anchor = DateTime.now()
        .subtract(Duration(seconds: elapsedSeconds))
        .millisecondsSinceEpoch;
    await _showTimer(
      title: 'Studying · $subjectLabel',
      body: 'Focus session running',
      chronometerAnchorMs: anchor,
      actions: const [
        AndroidNotificationAction(kActionPause, 'Pause',
            showsUserInterface: true),
        AndroidNotificationAction(kActionEnd, 'Finish',
            showsUserInterface: true),
      ],
    );
  }

  Future<void> showTimerPaused({
    required String subjectLabel,
    required int elapsedSeconds,
  }) async {
    if (!_ready) return;
    final m = elapsedSeconds ~/ 60;
    await _showTimer(
      title: '$subjectLabel · paused',
      body: '$m min studied so far',
      chronometerAnchorMs: null,
      actions: const [
        AndroidNotificationAction(kActionResume, 'Resume',
            showsUserInterface: true),
        AndroidNotificationAction(kActionEnd, 'Finish',
            showsUserInterface: true),
      ],
    );
  }

  Future<void> _showTimer({
    required String title,
    required String body,
    required int? chronometerAnchorMs,
    required List<AndroidNotificationAction> actions,
  }) async {
    try {
      await _plugin.show(
        id: _timerNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            _timerChannelId,
            'Active study session',
            channelDescription: 'Shows the running focus timer.',
            importance: Importance.low,
            priority: Priority.low,
            icon: _statusIcon,
            color: _notificationColor,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            showWhen: chronometerAnchorMs != null,
            usesChronometer: chronometerAnchorMs != null,
            when: chronometerAnchorMs,
            category: AndroidNotificationCategory.stopwatch,
            visibility: NotificationVisibility.public,
            actions: actions,
          ),
        ),
      );
    } catch (e) {
      _log('timer notification failed: $e');
    }
  }

  Future<void> cancelTimer() async {
    try {
      await _plugin.cancel(id: _timerNotificationId);
    } catch (e) {
      _log('cancel timer failed: $e');
    }
  }

  // ── Daily study reminder ────────────────────────────────────────────────

  /// Replaces all scheduled reminders with one per day for the next
  /// [kReminderHorizonDays] days at [minuteOfDay].
  ///
  /// Today's reminder is skipped when [todayTargetReached]: no nagging after
  /// the goal is met. Copy is deliberately neutral and only contains facts
  /// that are true at the scheduled day (days to the exam).
  Future<void> scheduleStudyReminders({
    required bool enabled,
    required int minuteOfDay,
    required DateTime? examDate,
    required bool todayTargetReached,
    DateTime? now,
  }) async {
    if (!_ready) return;
    await cancelReminders();
    if (!enabled) return;

    final clock = now ?? DateTime.now();
    final today = dayOf(clock);
    final hour = (minuteOfDay ~/ 60) % 24;
    final minute = minuteOfDay % 60;

    for (var i = 0; i < kReminderHorizonDays; i++) {
      final day = addDays(today, i);
      final at = DateTime(day.year, day.month, day.day, hour, minute);
      if (!at.isAfter(clock.add(const Duration(minutes: 1)))) continue;
      if (i == 0 && todayTargetReached) continue;

      final daysLeft = examDate == null ? null : daysBetween(day, examDate);
      final String body;
      if (daysLeft == null || daysLeft < 0) {
        body = 'Your study session is waiting.';
      } else if (daysLeft == 0) {
        body = 'Exam day. Good luck.';
      } else {
        body = '$daysLeft ${daysLeft == 1 ? 'day' : 'days'} to CAT. '
            'Start today\'s session.';
      }

      final utc = at.toUtc();
      try {
        await _plugin.zonedSchedule(
          id: _reminderFirstId + i,
          title: 'Time to study',
          body: body,
          scheduledDate: tz.TZDateTime.utc(
              utc.year, utc.month, utc.day, utc.hour, utc.minute),
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              _reminderChannelId,
              'Daily study reminder',
              channelDescription:
                  'One gentle reminder per day, at the time you choose.',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              icon: _statusIcon,
              color: _notificationColor,
              category: AndroidNotificationCategory.reminder,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        _log('schedule reminder failed: $e');
        break;
      }
    }
  }

  Future<void> cancelReminders() async {
    for (var i = 0; i < kReminderHorizonDays; i++) {
      try {
        await _plugin.cancel(id: _reminderFirstId + i);
      } catch (e) {
        _log('cancel reminder failed: $e');
        return;
      }
    }
  }

  void _log(String message) {
    if (kDebugMode) debugPrint('NotificationService: $message');
  }
}
