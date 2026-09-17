import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Single shared instance of FlutterLocalNotificationsPlugin used by both
/// BrutalCoachService and TimerNotificationService. Before this existed,
/// each service instantiated its own plugin object -- two separate
/// initialize() calls race each other on startup and the second one can
/// silently no-op, leaving one service's channel never registered.
final FlutterLocalNotificationsPlugin sharedNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

/// Identity of the ongoing "studying now" notification.
///
/// These live here, next to the shared plugin, rather than in
/// timer_notification_service.dart, so that BrutalCoachService can reference
/// the timer's notification ID without importing the timer service (which
/// imports BrutalCoachService right back for its readiness signal).
const int kTimerNotificationId = 7777;
const String kTimerChannelId = 'cat_os_active_timer';

/// Cancels every CAT OS notification EXCEPT the ongoing active-timer one.
///
/// THIS IS THE FIX FOR "the notification vanishes when I minimise the app."
///
/// The coach cancels notifications in a lot of places -- goal reached, coach
/// toggled off, an inactive weekday, and as a clean slate before every
/// re-schedule -- and every one of those used to call `plugin.cancelAll()`.
/// cancelAll() is indiscriminate: it wipes the ongoing timer notification
/// (id 7777) along with the scheduled coach reminders.
///
/// The killer path was ShellScreen's lifecycle observer: backgrounding the
/// app fires `evaluateAndPunish()`, which begins by clearing the slate with
/// cancelAll() -- so the exact moment you pressed Home, the running timer's
/// notification was deleted. It looked like Android was suppressing an
/// ongoing notification; the app was deleting it itself.
///
/// This walks pending (scheduled-but-not-yet-fired) and active (currently
/// posted) notifications and cancels them individually, skipping the timer.
Future<void> cancelAllExceptActiveTimer() async {
  final cancelled = <int>{};

  // Scheduled-but-not-yet-fired: the coach's zonedSchedule entries.
  try {
    final pending = await sharedNotificationsPlugin
        .pendingNotificationRequests();
    for (final request in pending) {
      if (request.id == kTimerNotificationId) continue;
      if (!cancelled.add(request.id)) continue;
      await sharedNotificationsPlugin.cancel(id: request.id);
    }
  } catch (e) {
    debugPrint('cancelAllExceptActiveTimer: pending sweep failed: $e');
  }

  // Already posted and sitting in the shade: fired coach reminders and
  // positive nudges. Android 6+ only; a failure here is not fatal.
  try {
    final active = await sharedNotificationsPlugin.getActiveNotifications();
    for (final notification in active) {
      final id = notification.id;
      if (id == null || id == kTimerNotificationId) continue;
      if (!cancelled.add(id)) continue;
      await sharedNotificationsPlugin.cancel(id: id);
    }
  } catch (e) {
    debugPrint('cancelAllExceptActiveTimer: active sweep failed: $e');
  }
}
