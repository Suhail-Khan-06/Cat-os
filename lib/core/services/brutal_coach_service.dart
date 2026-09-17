// ignore_for_file: unused_element

import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:cat_os/core/constants/app_constants.dart' show CatSubject;
import 'package:cat_os/core/services/accountability_copy_engine.dart';
import 'package:cat_os/core/services/notification_log_service.dart';
import 'package:cat_os/core/services/shared_notifications_plugin.dart';

class BrutalCoachService {
  static final BrutalCoachService _instance = BrutalCoachService._internal();
  factory BrutalCoachService() => _instance;
  BrutalCoachService._internal();

  final FlutterLocalNotificationsPlugin _plugin = sharedNotificationsPlugin;
  final Random _random = Random();

  static const String _lastScheduledDayKey = 'coach_last_scheduled_day';

  // Bump this whenever the AndroidNotificationChannel definition for the
  // active-timer channel changes below. See init() for why the delete is
  // version-gated instead of unconditional.
  static const String _timerChannelVersionKey = 'timer_channel_version';
  static const int _timerChannelVersion = 2;
  bool _isEvaluating = false;

  // ── Readiness signal ────────────────────────────────────────────────────
  // init() runs async, kicked off from a post-frame callback in ShellScreen
  // (see the comment there) so it never blocks the first paint. That means
  // there is a real window -- typically well under a second, but not zero --
  // during which the shared plugin isn't initialized and the active-timer
  // channel doesn't exist yet. If a fast user reaches the Timer tab and taps
  // Start inside that window, plugin.show() runs against a channel/plugin
  // that isn't ready, and because TimerNotifier fires it off without
  // awaiting or catching, the failure was previously silent -- the
  // notification just never appeared, with nothing in the logs to explain
  // why. `ready` lets callers wait for init() to actually finish (bounded by
  // their own timeout) instead of racing it blind.
  final Completer<void> _readyCompleter = Completer<void>();
  Future<void> get ready => _readyCompleter.future;

  // ── Initialize Native Assets ───────────────────────────────────────────────
  Future<void> init({
    void Function(NotificationResponse)? onNotificationResponse,
  }) async {
    try {
      tz.initializeTimeZones();
      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      // Deliberately NOT wiring onDidReceiveBackgroundNotificationResponse
      // here. Every action on the active-timer notification uses
      // showsUserInterface: true, which brings the app to the foreground and
      // routes through onDidReceiveNotificationResponse below instead -- so
      // the background path should never legitimately fire for anything this
      // app schedules. Wiring the same handler to both would be actively
      // dangerous if it ever did fire anyway: the background path runs in a
      // separate isolate that can't see appProviderContainer (isolates don't
      // share memory in Dart), so handleTimerNotificationResponse would throw
      // a LateInitializationError trying to read it there instead of quietly
      // doing nothing.
      await _plugin.initialize(
        settings: const InitializationSettings(android: androidSettings),
        onDidReceiveNotificationResponse: onNotificationResponse,
      );

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
      try {
        const platform = MethodChannel('cat_os/battery');
        await platform.invokeMethod('requestIgnoreBatteryOptimizations');
      } catch (e) {
        debugPrint('Battery optimization request failed: $e');
      }

      // Android caches a channel's settings (importance, sound, badge, etc.)
      // the first time it's created on a given install and silently ignores
      // any later createNotificationChannel() call with the same ID -- the
      // only way to change them is delete then recreate.
      //
      // BUT: deleteNotificationChannel() also cancels every notification
      // currently posted to that channel. Doing it unconditionally on every
      // launch meant that if a timer notification had survived an app
      // restart, opening the app destroyed it. So the delete is now gated
      // behind a stored settings version and only runs when the channel
      // definition below has actually changed.
      final prefs = await SharedPreferences.getInstance();
      final installedVersion = prefs.getInt(_timerChannelVersionKey) ?? 0;

      if (installedVersion != _timerChannelVersion) {
        await androidPlugin?.deleteNotificationChannel(
          channelId: kTimerChannelId,
        );
      }

      // Pre-create the active-timer channel at startup so it exists before
      // the first timer.start() call, not during it. Channel creation after
      // a notification is already firing can cause the first show() to use
      // the wrong channel priority.
      await androidPlugin?.createNotificationChannel(
        const AndroidNotificationChannel(
          kTimerChannelId,
          'Active study session',
          description:
              'Persistent notification while a study timer is running or paused',
          importance: Importance.low,
          playSound: false,
          enableVibration: false,
          showBadge: false,
        ),
      );

      await prefs.setInt(_timerChannelVersionKey, _timerChannelVersion);
    } finally {
      // Always release anyone awaiting `ready`, success or failure -- a
      // permission dialog that never resolves shouldn't also mean the timer
      // notification silently hangs forever waiting for a green light that
      // never comes. TimerNotificationService treats a completed-with-error
      // case the same as "give up waiting, try anyway."
      if (!_readyCompleter.isCompleted) {
        _readyCompleter.complete();
      }
    }
  }

  // ── Public method to wipe outstanding punishments when studying ────────────
  /// Clears the coach's notifications.
  ///
  /// Deliberately NOT plugin.cancelAll(): this is called from the coach
  /// toggle, from inactive-weekday skips, and from the app-backgrounded
  /// lifecycle hook, and an indiscriminate cancelAll() there was deleting
  /// the ongoing timer notification out from under a running session.
  Future<void> cancelAll() async {
    await cancelAllExceptActiveTimer();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastScheduledDayKey);
    await NotificationLogService().clearFutureScheduled();
  }

  // ── Carrot alongside the stick (engagement fix 2.5) ─────────────────────
  // Fires an immediate, friendly notification right after a good session --
  // a goal hit or a streak continued -- instead of only ever threatening
  // about missed targets.
  int _positiveNudgeId = 5000;
  Future<void> showPositiveNudge({
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'cat_os_positive_nudge',
      'Nice work',
      channelDescription: 'Friendly encouragement after a good session',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      playSound: true,
      category: AndroidNotificationCategory.status,
    );

    try {
      await _plugin.show(
        id: _positiveNudgeId++,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(android: androidDetails),
      );
      // New: log to notification history so it shows up in the in-app
      // notification center, not just as a fleeting system notification.
      await NotificationLogService().log(NotificationLogEntry(
        title: title,
        body: body,
        time: DateTime.now(),
        kind: NotificationLogKind.sent,
      ));
    } catch (e) {
      debugPrint('Failed to show positive nudge: $e');
    }
  }

  // New feature: configurable quiet hours instead of a fixed 10pm cutoff.
  static const _quietStartKey = 'quiet_hours_start';
  static const _quietEndKey = 'quiet_hours_end';

  Future<(int start, int end)> getQuietHours() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      prefs.getInt(_quietStartKey) ?? 6,
      prefs.getInt(_quietEndKey) ?? 22,
    );
  }

  Future<void> setQuietHours({required int start, required int end}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_quietStartKey, start);
    await prefs.setInt(_quietEndKey, end);
  }

  // ── The Core Logic Pipeline ────────────────────────────────────────────────
  Future<void> evaluateAndPunish({
    required int currentSeconds,
    required int targetSeconds,
    bool forceReschedule = false,
    // Engagement fix 2.5: once a long streak is established, taper the
    // brutal-notification frequency instead of always assuming failure --
    // the tone should evolve with actual behavior. At 7+ days, only
    // schedule on alternating days.
    int streak = 0,
    // New: "perfect time to push" -- the hour (0-23) this person most often
    // starts studying, computed from their own session history by the
    // caller (which has access to the session providers). When set, the
    // first reminder is placed shortly before this hour instead of at a
    // random offset, so the nudge lands right when it's actually useful.
    int? preferredHour,
    // Phase 2: the exam date notifications count down to. Passed by the
    // caller (which reads appSettingsProvider) rather than hardcoded here,
    // since the user can edit it from Settings.
    required DateTime examDate,
    // Phase 2: the section that's gone longest without a session, and how
    // long -- from weakSubjectGapProvider. Null until there's enough
    // session history to trust the signal (see that provider).
    CatSubject? weakSubject,
    int? weakSubjectGapDays,
  }) async {
    if (_isEvaluating) return;
    _isEvaluating = true;

    try {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();

      // Goal achieved → remove all pending notifications cleanly
      if (currentSeconds >= targetSeconds) {
        await cancelAllExceptActiveTimer();
        await prefs.remove(_lastScheduledDayKey);
        await NotificationLogService().clearFutureScheduled();
        return;
      }

      // Long streak: taper to every other day so the coach doesn't keep
      // hammering someone who is clearly already showing up consistently.
      if (streak >= 7 && !forceReschedule) {
        final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
        if (dayOfYear.isOdd) {
          return;
        }
      }

      final todayKey = '${now.year}-${now.month}-${now.day}';
      final lastScheduled = prefs.getString(_lastScheduledDayKey);

      // Explicit override sequence
      if (forceReschedule) {
        await cancelAllExceptActiveTimer();
        await prefs.remove(_lastScheduledDayKey);
      }

      // Daily execution guard checks
      if (!forceReschedule && lastScheduled == todayKey) {
        return;
      }

      await cancelAllExceptActiveTimer();
      await NotificationLogService().clearFutureScheduled();

      final (quietStart, quietEnd) = await getQuietHours();
      await _armAmbushNotifs(
        startHour: quietStart,
        endHour: quietEnd,
        preferredHour: preferredHour,
        currentSeconds: currentSeconds,
        targetSeconds: targetSeconds,
        streak: streak,
        examDate: examDate,
        weakSubject: weakSubject,
        weakSubjectGapDays: weakSubjectGapDays,
      );

      await prefs.setString(_lastScheduledDayKey, todayKey);
    } finally {
      _isEvaluating = false;
    }
  }

  // ── Schedule native alarms ─────────────────────────────────────────────────
  //
  // Slot-based scheduling: divide 6am–10pm into 4 named windows, place one
  // notification at a random minute inside each. This guarantees coverage
  // across the whole day regardless of when the app is backgrounded — no more
  // 4 notifications clustered in the next 3 hours because the user happened
  // to switch apps at 9am.
  //
  // Each slot fires at a different random minute every day so the timing never
  // becomes predictable (predictable = ignored). The morning slot is the only
  // one that gets the preferred-hour nudge, giving one precisely-timed push
  // per day right before the user's usual study start.
  //
  //   Slot 0 — Morning    06:00–09:59
  //   Slot 1 — Midday     10:00–13:59
  //   Slot 2 — Afternoon  14:00–17:59
  //   Slot 3 — Evening    18:00–21:59  (last fire no later than 21:59)

  static const List<(int, int)> _slots = [
    (6, 9),
    (10, 13),
    (14, 17),
    (18, 21),
  ];

  Future<void> _armAmbushNotifs({
    required int startHour,
    required int endHour,
    int? preferredHour,
    int currentSeconds = 0,
    int targetSeconds = 0,
    int streak = 0,
    required DateTime examDate,
    CatSubject? weakSubject,
    int? weakSubjectGapDays,
  }) async {
    final now = DateTime.now();
    int notifIndex = 0;

    for (int s = 0; s < _slots.length; s++) {
      final slotStartH = _slots[s].$1;
      final slotEndH = _slots[s].$2;

      final slotStart = DateTime(now.year, now.month, now.day, slotStartH, 0);
      final slotEnd = DateTime(now.year, now.month, now.day, slotEndH, 59);

      // Entire slot already passed — skip.
      if (now.isAfter(slotEnd)) continue;

      // Slot is outside user quiet hours — skip.
      if (slotEndH <= startHour || slotStartH >= endHour) continue;

      // Pick a random time inside the slot.
      final slotMinutes = slotEnd.difference(slotStart).inMinutes; // ~239
      var scheduledAt =
          slotStart.add(Duration(minutes: _random.nextInt(slotMinutes)));

      // Morning slot only: if we know the user's preferred start hour and it
      // falls inside this slot and hasn't passed yet, anchor the notification
      // ~20 min before that hour (±5 min jitter) for a targeted daily push.
      if (s == 0 && preferredHour != null) {
        final anchor = DateTime(now.year, now.month, now.day, preferredHour, 0)
            .subtract(const Duration(minutes: 20))
            .add(Duration(minutes: _random.nextInt(11))); // 0–10 min jitter

        if (anchor.isAfter(now) &&
            anchor.isAfter(slotStart) &&
            anchor.isBefore(slotEnd)) {
          scheduledAt = anchor;
        }
      }

      // Chosen time already passed (random landed in the past part of slot).
      // Push to a random time in the remaining window instead.
      if (!scheduledAt.isAfter(now)) {
        final remaining = slotEnd.difference(now).inMinutes;
        if (remaining < 5) continue;
        scheduledAt =
            now.add(Duration(minutes: 5 + _random.nextInt(remaining - 4)));
      }

      final copy = AccountabilityCopyEngine.build(
        scheduledAt: scheduledAt,
        examDate: examDate,
        currentSeconds: currentSeconds,
        targetSeconds: targetSeconds,
        streak: streak,
        weakSubject: weakSubject,
        weakSubjectGapDays: weakSubjectGapDays,
      );

      if (copy == null) continue;

      const androidDetails = AndroidNotificationDetails(
        'cat_os_brutal_coach',
        'Brutal Coach',
        channelDescription: 'Daily accountability updates for CAT',
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        groupKey: 'cat_os_coach_group',
        styleInformation: BigTextStyleInformation(
          '',
          htmlFormatBigText: false,
          contentTitle: '',
          summaryText: 'CAT OS Accountability',
        ),
        category: AndroidNotificationCategory.reminder,
      );

      try {
        await _plugin.zonedSchedule(
          id: 9000 + notifIndex,
          title: copy.title,
          body: copy.body,
          scheduledDate: tz.TZDateTime.from(scheduledAt, tz.local),
          notificationDetails:
              const NotificationDetails(android: androidDetails),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        );
        await NotificationLogService().log(NotificationLogEntry(
          title: copy.title,
          body: copy.body,
          time: scheduledAt,
          kind: NotificationLogKind.scheduled,
        ));
        notifIndex++;
      } catch (e) {
        debugPrint('Exact alarm permission denied for slot $s: $e');
      }
    }
  }
}
