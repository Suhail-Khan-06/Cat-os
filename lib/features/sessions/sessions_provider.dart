import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'session_record.dart';
import 'session_repository.dart';

/// All saved sessions, newest first. This is the single source of truth that
/// streaks, daily goals, heatmap, subject totals and history all derive from,
/// so saving or deleting a session updates every screen consistently.
final sessionsProvider =
    AsyncNotifierProvider<SessionsNotifier, List<SessionRecord>>(
  SessionsNotifier.new,
);

class SessionsNotifier extends AsyncNotifier<List<SessionRecord>> {
  SessionRepository get _repo => ref.read(sessionRepositoryProvider);

  @override
  Future<List<SessionRecord>> build() => _repo.all();

  List<SessionRecord> get _current => state.valueOrNull ?? const [];

  Future<void> add(SessionRecord s) async {
    await _repo.upsert(s);
    final next = [for (final x in _current) if (x.id != s.id) x, s]
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    state = AsyncData(next);
  }

  /// Optimistic: leaves the visible list immediately (a swiped-away
  /// Dismissible must leave the widget tree in the same frame), then persists.
  /// If the write fails the list is re-read from the database.
  Future<void> remove(String id) async {
    state = AsyncData([for (final x in _current) if (x.id != id) x]);
    try {
      await _repo.delete(id);
    } catch (_) {
      state = AsyncData(await _repo.all());
      rethrow;
    }
  }

  Future<void> setNote(String id, String? note) async {
    final existing = _current.where((s) => s.id == id);
    if (existing.isEmpty) return;
    final trimmed = note?.trim();
    final updated = trimmed == null || trimmed.isEmpty
        ? existing.first.copyWith(clearNote: true)
        : existing.first.copyWith(note: trimmed);
    await add(updated);
  }

  /// Re-reads from the database (used after a backup import).
  Future<void> reload() async {
    state = AsyncData(await _repo.all());
  }
}
