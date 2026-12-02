import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'time/day_utils.dart';

/// Overridden in main() with the already-opened instances, so every provider
/// below can read them synchronously.
final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('prefsProvider must be overridden'),
);

final databaseProvider = Provider<Database>(
  (ref) => throw UnimplementedError('databaseProvider must be overridden'),
);

/// The current local calendar day. Changes at midnight, and re-checks when the
/// app returns to the foreground, so a screen left open overnight (or a phone
/// whose clock/timezone changed) never keeps showing yesterday as "today".
final todayProvider = NotifierProvider<TodayNotifier, DateTime>(
  TodayNotifier.new,
);

class TodayNotifier extends Notifier<DateTime> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  DateTime build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() {
      WidgetsBinding.instance.removeObserver(this);
      _midnight?.cancel();
    });
    _armMidnightTimer();
    return dayOf(DateTime.now());
  }

  void _armMidnightTimer() {
    _midnight?.cancel();
    final now = DateTime.now();
    final nextMidnight = addDays(dayOf(now), 1);
    // +2 s so we are safely on the new day when the timer fires.
    _midnight = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 2),
      refresh,
    );
  }

  /// Re-reads the clock. Safe to call at any time.
  void refresh() {
    final today = dayOf(DateTime.now());
    if (!isSameDay(today, state)) state = today;
    _armMidnightTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }
}
