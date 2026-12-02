import 'package:intl/intl.dart';

/// `1h 05m`, `45m`, `0m`. Used for totals.
String formatDuration(int seconds) {
  if (seconds < 0) seconds = 0;
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  if (h > 0) return '${h}h ${m.toString().padLeft(2, '0')}m';
  return '${m}m';
}

/// Clock style: `05:07` or `1:05:07`. Used by the live timer.
String formatClock(int seconds) {
  if (seconds < 0) seconds = 0;
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  final mm = m.toString().padLeft(2, '0');
  final ss = s.toString().padLeft(2, '0');
  return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
}

/// `60 -> "60"`, `61.5 -> "61.5"`. Scores may be fractional.
String formatScore(num value) {
  if (value == value.roundToDouble()) return value.round().toString();
  return value.toStringAsFixed(1);
}

String formatMinuteOfDay(int minuteOfDay) {
  final h = (minuteOfDay ~/ 60) % 24;
  final m = minuteOfDay % 60;
  return DateFormat.jm().format(DateTime(2000, 1, 1, h, m));
}

String greetingFor(DateTime now) {
  final h = now.hour;
  if (h < 5) return 'Still up';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  if (h < 22) return 'Good evening';
  return 'Late session';
}

/// Axis label for an hours value: `3.2h`, `3h`, `12h`.
String formatAxisHours(double hours) {
  if (hours >= 10) return '${hours.round()}h';
  final s = hours.toStringAsFixed(1);
  return '${s.endsWith('.0') ? s.substring(0, s.length - 2) : s}h';
}
