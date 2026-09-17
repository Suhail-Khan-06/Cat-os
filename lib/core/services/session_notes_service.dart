import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// New feature (Section 3): quick note field after a session ("struggled
/// with LR sets"). Stored as a SharedPreferences JSON map keyed by the
/// session's Isar id, rather than as a field on StudySession -- adding a
/// field to an existing Isar collection needs its `.g.dart` regenerated via
/// build_runner, which needs a Flutter/Dart toolchain this environment
/// doesn't have. This keeps the feature fully functional without touching
/// the Isar schema.
class SessionNotesService {
  static const _key = 'session_notes';

  Future<Map<int, String>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return {};

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map((k, v) => MapEntry(int.parse(k), v as String));
  }

  Future<String?> getNote(int sessionId) async {
    final all = await getAll();
    return all[sessionId];
  }

  Future<void> setNote(int sessionId, String note) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await getAll();

    if (note.trim().isEmpty) {
      all.remove(sessionId);
    } else {
      all[sessionId] = note.trim();
    }

    final encoded = jsonEncode(all.map((k, v) => MapEntry(k.toString(), v)));
    await prefs.setString(_key, encoded);
  }
}

final sessionNotesServiceProvider = Provider((ref) => SessionNotesService());

final sessionNotesProvider = FutureProvider<Map<int, String>>((ref) async {
  return ref.watch(sessionNotesServiceProvider).getAll();
});
