import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import 'syllabus_catalog.dart';
import 'topic_progress.dart';
import 'topic_repository.dart';

final topicProgressProvider =
    AsyncNotifierProvider<TopicProgressNotifier, Map<String, TopicProgress>>(
  TopicProgressNotifier.new,
);

class TopicProgressNotifier extends AsyncNotifier<Map<String, TopicProgress>> {
  TopicRepository get _repo => ref.read(topicRepositoryProvider);

  @override
  Future<Map<String, TopicProgress>> build() => _repo.all();

  Map<String, TopicProgress> get _current => state.valueOrNull ?? const {};

  /// First study, or "studied again": restarts the revision schedule.
  Future<void> markStudied(String topicId) async {
    final now = DateTime.now();
    final p = TopicProgress.studied(
      topicId,
      ref.read(todayProvider),
      now: now,
      createdAt: _current[topicId]?.createdAt,
    );
    await _repo.upsert(p);
    state = AsyncData({..._current, topicId: p});
  }

  Future<void> review(String topicId, {required bool good}) async {
    final existing = _current[topicId];
    if (existing == null) return;
    final p = existing.afterReview(
      ref.read(todayProvider),
      good: good,
      now: DateTime.now(),
    );
    await _repo.upsert(p);
    state = AsyncData({..._current, topicId: p});
  }

  Future<void> reset(String topicId) async {
    await _repo.delete(topicId);
    state = AsyncData({..._current}..remove(topicId));
  }

  Future<void> reload() async {
    state = AsyncData(await _repo.all());
  }
}

typedef DueTopic = ({SyllabusTopic topic, TopicProgress progress});

/// Topics whose revision is due today or overdue, most overdue first. Topics
/// the catalog does not know (e.g. from a newer backup) are ignored.
final dueTopicsProvider = Provider<List<DueTopic>>((ref) {
  final today = ref.watch(todayProvider);
  final progress = ref.watch(topicProgressProvider).valueOrNull ?? const {};
  final due = <DueTopic>[];
  for (final topic in kSyllabus) {
    final p = progress[topic.id];
    if (p != null && p.isDue(today)) due.add((topic: topic, progress: p));
  }
  due.sort((a, b) => a.progress.nextDueOn!.compareTo(b.progress.nextDueOn!));
  return due;
});
