import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// New feature: a real notification history so the bell icon opens an
/// actual inbox instead of just a settings shortcut. Stored as a bounded
/// JSON list in SharedPreferences (same pattern as mock tests / session
/// notes — no Isar schema change needed).
enum NotificationLogKind { sent, scheduled }

class NotificationLogEntry {
  final String title;
  final String body;
  final DateTime time;
  final NotificationLogKind kind;

  const NotificationLogEntry({
    required this.title,
    required this.body,
    required this.time,
    required this.kind,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'body': body,
        'time': time.toIso8601String(),
        'kind': kind.name,
      };

  factory NotificationLogEntry.fromJson(Map<String, dynamic> json) =>
      NotificationLogEntry(
        title: json['title'] as String,
        body: json['body'] as String,
        time: DateTime.parse(json['time'] as String),
        kind: NotificationLogKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => NotificationLogKind.sent,
        ),
      );
}

class NotificationLogService {
  static const _key = 'notification_log';
  static const _maxEntries = 40;

  Future<List<NotificationLogEntry>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final entries = raw
        .map((s) =>
            NotificationLogEntry.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
    entries.sort((a, b) => b.time.compareTo(a.time));
    return entries;
  }

  Future<void> log(NotificationLogEntry entry) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    raw.add(jsonEncode(entry.toJson()));

    // Keep it bounded — this is a lightweight history, not an archive.
    final trimmed = raw.length > _maxEntries
        ? raw.sublist(raw.length - _maxEntries)
        : raw;

    await prefs.setStringList(_key, trimmed);
  }

  /// Removes any log entries for reminders scheduled in the future --
  /// called when those reminders are cancelled (goal hit, coach turned
  /// off, etc.) so the notification center doesn't keep showing
  /// "upcoming" entries that will actually never fire.
  Future<void> clearFutureScheduled() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final now = DateTime.now();

    final kept = raw.where((s) {
      final json = jsonDecode(s) as Map<String, dynamic>;
      final entry = NotificationLogEntry.fromJson(json);
      final isFutureScheduled =
          entry.kind == NotificationLogKind.scheduled && entry.time.isAfter(now);
      return !isFutureScheduled;
    }).toList();

    await prefs.setStringList(_key, kept);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

final notificationLogServiceProvider =
    Provider((ref) => NotificationLogService());

final notificationLogProvider =
    FutureProvider<List<NotificationLogEntry>>((ref) async {
  return ref.watch(notificationLogServiceProvider).getAll();
});
