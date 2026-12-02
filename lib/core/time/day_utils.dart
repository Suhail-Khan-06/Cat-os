/// Calendar-day helpers.
///
/// A "day" everywhere in the app is a local calendar date represented as a
/// [DateTime] at local midnight. All arithmetic goes through [addDays] /
/// [daysBetween] rather than `Duration(days: n)`, because adding 24 h to a
/// local midnight lands on 23:00 or 01:00 on daylight-saving transitions and
/// then silently produces the wrong date.
library;

DateTime dayOf(DateTime t) => DateTime(t.year, t.month, t.day);

DateTime addDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

/// Whole calendar days from [from] to [to] (negative if [to] is earlier).
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Monday of the week containing [d].
DateTime startOfWeek(DateTime d) =>
    addDays(dayOf(d), -(d.weekday - DateTime.monday));

/// `yyyy-MM-dd`, the storage format for calendar days. Timezone-independent
/// on purpose: a task planned for "2027-01-05" stays on that date if the
/// phone changes timezone.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Parses [dayKey] output. Returns null for anything malformed (including
/// impossible dates such as 2027-02-31).
DateTime? tryParseDayKey(String? s) {
  if (s == null) return null;
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final y = int.parse(m.group(1)!);
  final mo = int.parse(m.group(2)!);
  final d = int.parse(m.group(3)!);
  final parsed = DateTime(y, mo, d);
  if (parsed.year != y || parsed.month != mo || parsed.day != d) return null;
  return parsed;
}

/// Splits [durationSeconds] of focus time, spanning wall-clock
/// [start]..[end], across the calendar days it touches, proportionally to the
/// wall-clock overlap with each day. The returned values always sum to
/// exactly [durationSeconds].
///
/// This is what makes a 23:30 -> 00:30 session count 30 min towards each day
/// instead of 60 min towards the day it started.
Map<DateTime, int> splitSecondsByDay({
  required DateTime start,
  required DateTime end,
  required int durationSeconds,
}) {
  if (durationSeconds <= 0) return const {};
  final startDay = dayOf(start);
  if (!end.isAfter(start)) return {startDay: durationSeconds};

  final totalMicros = end.difference(start).inMicroseconds;
  final result = <DateTime, int>{};
  var allocated = 0;
  var day = startDay;
  while (true) {
    final nextDay = addDays(day, 1);
    final segStart = start.isAfter(day) ? start : day;
    final segEnd = end.isBefore(nextDay) ? end : nextDay;
    final isLast = !end.isAfter(nextDay);
    int share;
    if (isLast) {
      share = durationSeconds - allocated;
    } else {
      final micros = segEnd.difference(segStart).inMicroseconds;
      share = (durationSeconds * micros / totalMicros).round();
      if (allocated + share > durationSeconds) {
        share = durationSeconds - allocated;
      }
    }
    if (share > 0) {
      result[day] = (result[day] ?? 0) + share;
      allocated += share;
    }
    if (isLast) break;
    day = nextDay;
  }
  return result;
}
