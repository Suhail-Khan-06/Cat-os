import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'brutal_coach_service.dart';
import 'shared_notifications_plugin.dart';

// kTimerNotificationId / kTimerChannelId now live in
// shared_notifications_plugin.dart so BrutalCoachService can reference the
// timer's ID without a circular import. Re-exported here so existing
// imports of this file keep compiling.
export 'shared_notifications_plugin.dart'
    show kTimerNotificationId, kTimerChannelId;

/// Shows, updates, and cancels the ongoing "studying now" notification.
/// Same idea as the phone's built-in stopwatch/timer app: visible the
/// entire time a session is running or paused, not dismissible by swiping,
/// with Pause/Resume and End action buttons on the notification itself.
///
/// HONEST LIMITATION: this uses flutter_local_notifications, not a true
/// Android foreground service. What that means in practice:
///
/// - The notification stays visible and the Chronometer counter keeps
///   ticking on its own (Android renders the live time from a fixed
///   "started at" timestamp -- the app process doesn't need to stay
///   alive for the displayed numbers to keep moving).
///
/// - But the Dart timer in TimerNotifier only accumulates seconds while
///   the app process is alive. If Android's battery management kills the
///   process during a long background stretch, the displayed notification
///   time may drift from what actually gets saved. The lifecycle observer
///   in TimerNotifier already handles the common case (app backgrounded
///   briefly, then foregrounded), but a true foreground service would
///   close this gap completely. That requires native Kotlin code + manifest
///   changes + a real device to verify -- not something to build blind.
///
/// For a CAT prep timer (sessions typically 25-90 min, phone not usually
/// process-killed mid-session), this tradeoff is acceptable.
class TimerNotificationService {
  static final TimerNotificationService _instance =
      TimerNotificationService._internal();
  factory TimerNotificationService() => _instance;
  TimerNotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin = sharedNotificationsPlugin;

  /// BrutalCoachService.init() -- which calls plugin.initialize() and
  /// creates the 'cat_os_active_timer' channel -- runs from a post-frame
  /// callback in ShellScreen, not before runApp(). show() calls made before
  /// that finishes can silently fail: the channel doesn't exist yet on a
  /// fresh install, and neither showRunning() nor showPaused() were
  /// previously awaited or wrapped in error handling from TimerNotifier, so
  /// the failure never surfaced anywhere. Give init() a brief window to
  /// finish before showing; if it's still not done after that, proceed
  /// anyway rather than let a slow permission dialog block the timer
  /// notification indefinitely -- most calls to show() are also just
  /// re-shows of an already-running timer, where the channel is long since
  /// created and this resolves instantly.
  Future<void> _awaitReady() async {
    await BrutalCoachService()
        .ready
        .timeout(const Duration(seconds: 3), onTimeout: () {});
  }

  /// Called when the timer starts or resumes. Uses Android's native
  /// Chronometer view (usesChronometer: true + when: startedAt) so the
  /// elapsed time displayed on the notification updates every second
  /// without the app needing to push per-second updates.
  Future<void> showRunning({
    required String subjectLabel,
    required DateTime startedAt,
  }) async {
    final details = AndroidNotificationDetails(
      kTimerChannelId,
      'Active study session',
      channelDescription:
          'Persistent notification while a study timer is running or paused',
      // Low importance / no sound: this is an ongoing status row exactly
      // like the system clock app's notification, not an alert.
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true, // not dismissible by swiping
      autoCancel: false,
      onlyAlertOnce: true, // no sound/vibration on subsequent updates
      showWhen: true,
      usesChronometer: true,
      chronometerCountDown: false,
      when: startedAt.millisecondsSinceEpoch,
      category: AndroidNotificationCategory.stopwatch,
      // Shows the full notification on the lock screen instead of being
      // redacted -- low importance only controls sound/heads-up behavior,
      // it doesn't control lock-screen visibility on its own.
      visibility: NotificationVisibility.public,
      actions: const [
        AndroidNotificationAction(
          'timer_pause',
          'Pause',
          showsUserInterface: true, // brings app to foreground before firing
        ),
        AndroidNotificationAction(
          'timer_end',
          'End',
          showsUserInterface: true,
        ),
      ],
    );

    await _awaitReady();
    try {
      await _plugin.show(
        id: kTimerNotificationId,
        title: 'Studying · $subjectLabel',
        body: 'Tap Pause or End — or open the app to check progress.',
        notificationDetails: NotificationDetails(android: details),
      );
    } catch (e) {
      // Previously unobserved: this call was fired without await or a
      // catch from TimerNotifier.start(), so a failure here just meant the
      // notification silently never appeared. Still a soft-fail -- the
      // timer itself keeps running either way -- but now it's visible.
      debugPrint('TimerNotificationService.showRunning failed: $e');
    }
  }

  /// Called when the timer is paused. Switches to a static elapsed-time
  /// display (no Chronometer) and swaps Pause for Resume.
  Future<void> showPaused({
    required String subjectLabel,
    required int elapsedSeconds,
  }) async {
    final h = elapsedSeconds ~/ 3600;
    final m = (elapsedSeconds % 3600) ~/ 60;
    final s = elapsedSeconds % 60;
    final elapsed = h > 0
        ? '${h}h ${m}m paused'
        : m > 0
            ? '${m}m ${s.toString().padLeft(2, '0')}s paused'
            : '${s}s paused';

    final details = AndroidNotificationDetails(
      kTimerChannelId,
      'Active study session',
      channelDescription:
          'Persistent notification while a study timer is running or paused',
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      showWhen: false,
      usesChronometer: false,
      category: AndroidNotificationCategory.stopwatch,
      visibility: NotificationVisibility.public,
      actions: const [
        AndroidNotificationAction(
          'timer_resume',
          'Resume',
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          'timer_end',
          'End',
          showsUserInterface: true,
        ),
      ],
    );

    await _awaitReady();
    try {
      await _plugin.show(
        id: kTimerNotificationId,
        title: '$subjectLabel · paused',
        body: elapsed,
        notificationDetails: NotificationDetails(android: details),
      );
    } catch (e) {
      debugPrint('TimerNotificationService.showPaused failed: $e');
    }
  }

  /// Re-posts the notification for the current timer state.
  ///
  /// Called when the app returns to the foreground. If anything removed the
  /// notification while the app was in the background -- a stray cancel, a
  /// user swipe (Android 14+ lets users dismiss ongoing notifications), or
  /// the system reclaiming it -- this puts it back. Re-showing with the same
  /// ID when it is already visible is a silent no-op update, so this is safe
  /// to call unconditionally.
  Future<void> refresh({
    required String subjectLabel,
    required bool isRunning,
    required bool isPaused,
    required int elapsedSeconds,
  }) async {
    if (isRunning) {
      await showRunning(
        subjectLabel: subjectLabel,
        // Re-anchor the Chronometer to the true elapsed time rather than the
        // original start timestamp, so a paused-then-resumed session doesn't
        // display the paused minutes as if they had been studied.
        startedAt: DateTime.now().subtract(Duration(seconds: elapsedSeconds)),
      );
    } else if (isPaused) {
      await showPaused(
        subjectLabel: subjectLabel,
        elapsedSeconds: elapsedSeconds,
      );
    }
  }

  /// Removes the notification. Called when the session is saved or discarded.
  Future<void> cancel() async {
    try {
      await _plugin.cancel(id: kTimerNotificationId);
    } catch (e) {
      debugPrint('TimerNotificationService.cancel failed: $e');
    }
  }
}
