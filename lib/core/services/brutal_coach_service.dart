// ignore_for_file: unused_element

import 'dart:math';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:cat_os/core/constants/motivation_bank.dart';

class BrutalCoachService {
  static final BrutalCoachService _instance = BrutalCoachService._internal();
  factory BrutalCoachService() => _instance;
  BrutalCoachService._internal();
  List<Map<String, String>> _getLocalBankQuotes() {
    // Simply reference the list from the new file
    final bank = List<Map<String, String>>.from(brutalQuotes);
    bank.shuffle(_random);
    return bank.take(4).toList();
  }

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final Random _random = Random();

  static const String _lastScheduledDayKey = 'coach_last_scheduled_day';
  bool _isEvaluating = false;

  // ── Initialize Native Assets ───────────────────────────────────────────────
  Future<void> init() async {
    tz.initializeTimeZones();
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin
        .initialize(const InitializationSettings(android: androidSettings));

    final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.requestNotificationsPermission();
    await androidPlugin?.requestExactAlarmsPermission();
  }

  // ── Public method to wipe outstanding punishments when studying ────────────
  Future<void> cancelAll() async {
    await _plugin.cancelAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_lastScheduledDayKey);
  }

  // ── The Core Logic Pipeline ────────────────────────────────────────────────
  Future<void> evaluateAndPunish({
    required int currentSeconds,
    required int targetSeconds,
    bool forceReschedule = false,
  }) async {
    if (_isEvaluating) return;
    _isEvaluating = true;

    try {
      final now = DateTime.now();
      final prefs = await SharedPreferences.getInstance();

      // Goal achieved → remove all pending notifications cleanly
      if (currentSeconds >= targetSeconds) {
        await _plugin.cancelAll();
        await prefs.remove(_lastScheduledDayKey);
        return;
      }

      final todayKey = '${now.year}-${now.month}-${now.day}';
      final lastScheduled = prefs.getString(_lastScheduledDayKey);

      // Explicit override sequence
      if (forceReschedule) {
        await _plugin.cancelAll();
        await prefs.remove(_lastScheduledDayKey);
      }

      // Daily execution guard checks
      if (!forceReschedule && lastScheduled == todayKey) {
        return;
      }

      await _plugin.cancelAll();

      // Deploy the local bank
      final quotes = _getLocalBankQuotes();
      await _armAmbushNotifs(quotes);

      await prefs.setString(_lastScheduledDayKey, todayKey);
    } finally {
      _isEvaluating = false;
    }
  }

  // ── Schedule native alarms ─────────────────────────────────────────────────
  Future<void> _armAmbushNotifs(List<Map<String, String>> quotes) async {
    final now = DateTime.now();
    final endOfWindow = DateTime(now.year, now.month, now.day, 22, 0);

    const int minSpacingMins = 45;
    int cumulativeOffset = 20 + _random.nextInt(40);

    for (int i = 0; i < quotes.length.clamp(0, 4); i++) {
      final targetScheduleTime = now.add(Duration(minutes: cumulativeOffset));

      if (targetScheduleTime.isAfter(endOfWindow)) break;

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
          9000 + i,
          quotes[i]['title'] ?? '',
          quotes[i]['body'] ?? '',
          tz.TZDateTime.from(targetScheduleTime, tz.local),
          const NotificationDetails(android: androidDetails),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      } catch (e) {
        print('Exact alarm permission denied. Skipping: $e');
      }

      cumulativeOffset += minSpacingMins + _random.nextInt(45);
    }
  }
}
