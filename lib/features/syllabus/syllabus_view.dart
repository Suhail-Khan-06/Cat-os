import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/time/day_utils.dart';
import '../../core/widgets/common.dart';
import 'syllabus_catalog.dart';
import 'topic_progress.dart';
import 'topic_provider.dart';

/// Plain-language description of where a topic stands.
String describeTopic(TopicProgress? p, DateTime today) {
  if (p == null) return 'Not started';
  if (p.isCompleted) return 'All revisions done';
  final due = p.nextDueOn!;
  final diff = daysBetween(today, due);
  final step = 'Revision ${p.step + 1} of ${kRevisionIntervalsDays.length}';
  if (diff < 0) {
    return '$step · overdue by ${-diff} ${-diff == 1 ? 'day' : 'days'}';
  }
  if (diff == 0) return '$step · due today';
  if (diff == 1) return '$step · due tomorrow';
  return '$step · due in $diff days';
}

/// The revision ladder: one bar per interval (1, 3, 7, 14, 30 days). Filled
/// bars are revisions done; the next one is outlined. With [showLabels] each
/// bar is captioned with its interval.
class RevisionLadder extends StatelessWidget {
  const RevisionLadder({
    super.key,
    required this.progress,
    this.showLabels = false,
  });

  final TopicProgress? progress;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final done = progress == null
        ? 0
        : (progress!.isCompleted ? kRevisionIntervalsDays.length : progress!.step);
    final started = progress != null;
    final n = kRevisionIntervalsDays.length;
    final barHeight = showLabels ? 10.0 : 14.0;
    final barWidth = showLabels ? null : 5.0;

    Widget bar(int i) {
      final filled = i < done;
      final next = started && i == done && !(progress?.isCompleted ?? false);
      return Container(
        width: barWidth,
        height: barHeight,
        decoration: BoxDecoration(
          color: filled ? p.mark : Colors.transparent,
          borderRadius: BorderRadius.circular(1),
          border: Border.all(
            color: filled
                ? p.mark
                : (next ? p.mark : p.control.withValues(alpha: 0.6)),
            width: next ? 1.75 : 1,
          ),
        ),
      );
    }

    if (!showLabels) {
      return ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < n; i++) ...[
              if (i > 0) const SizedBox(width: 3),
              bar(i),
            ],
          ],
        ),
      );
    }

    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < n; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  bar(i),
                  const SizedBox(height: 4),
                  Text(
                    '${kRevisionIntervalsDays[i]}d',
                    textAlign: TextAlign.center,
                    style: context.text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The syllabus: what is due, then every topic by section.
class SyllabusView extends ConsumerWidget {
  const SyllabusView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(topicProgressProvider);
    final today = ref.watch(todayProvider);
    final due = ref.watch(dueTopicsProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => const LoadError('the syllabus'),
      data: (progress) {
        final started = kSyllabus.where((t) => progress.containsKey(t.id)).length;
        final completed =
            kSyllabus.where((t) => progress[t.id]?.isCompleted ?? false).length;

        return ListView(
          padding: const EdgeInsets.fromLTRB(
              Gap.screen, Gap.lg, Gap.screen, Gap.xxl),
          children: [
            MetricRow(metrics: [
              Metric(value: '$started of ${kSyllabus.length}', label: 'topics started'),
              Metric(value: '${due.length}', label: 'due for revision'),
              Metric(value: '$completed', label: 'fully revised'),
            ]),
            const SizedBox(height: Gap.md),
            Text(
              'Mark a topic as studied and it comes back after '
              '${kRevisionIntervalsDays.join(', ')} days.',
              style: context.text.bodySmall,
            ),
            if (due.isNotEmpty) ...[
              const SectionTitle('Due for revision'),
              for (final d in due) _DueRow(item: d, today: today),
            ],
            for (final section in CatSubject.sections) ...[
              _SectionHeader(
                subject: section,
                done: topicsFor(section)
                    .where((t) => progress.containsKey(t.id))
                    .length,
                total: topicsFor(section).length,
              ),
              for (final t in topicsFor(section))
                _TopicRow(topic: t, progress: progress[t.id], today: today),
            ],
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.subject,
    required this.done,
    required this.total,
  });

  final CatSubject subject;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl, bottom: Gap.sm),
      child: Semantics(
        header: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SubjectMark(subject, size: 12),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Text(subject.fullName, style: context.text.headlineSmall),
            ),
            const SizedBox(width: Gap.sm),
            Text('$done of $total started', style: context.text.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _DueRow extends ConsumerWidget {
  const _DueRow({required this.item, required this.today});
  final DueTopic item;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final notifier = ref.read(topicProgressProvider.notifier);
    return ListRow(
      title: item.topic.name,
      subtitle: '${item.topic.section.shortName} · '
          '${describeTopic(item.progress, today)}',
      leading: SubjectMark(item.topic.section),
      onTap: () => showTopicSheet(context, item.topic),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Needs more work: ${item.topic.name}',
            onPressed: () => notifier.review(item.topic.id, good: false),
            icon: const Icon(Icons.replay_rounded),
          ),
          IconButton(
            tooltip: 'Revised: ${item.topic.name}',
            onPressed: () => notifier.review(item.topic.id, good: true),
            icon: Icon(Icons.check_rounded, color: p.mark),
          ),
        ],
      ),
    );
  }
}

class _TopicRow extends StatelessWidget {
  const _TopicRow({
    required this.topic,
    required this.progress,
    required this.today,
  });

  final SyllabusTopic topic;
  final TopicProgress? progress;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final due = progress?.isDue(today) ?? false;
    return ListRow(
      title: topic.name,
      subtitle: describeTopic(progress, today),
      subtitleStyle: context.text.bodySmall!.copyWith(
        color: due ? p.danger : null,
        fontWeight: due ? FontWeight.w600 : null,
      ),
      trailing: RevisionLadder(progress: progress),
      onTap: () => showTopicSheet(context, topic),
    );
  }
}

Future<void> showTopicSheet(BuildContext context, SyllabusTopic topic) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    builder: (_) => _TopicSheet(topic: topic),
  );
}

class _TopicSheet extends ConsumerWidget {
  const _TopicSheet({required this.topic});
  final SyllabusTopic topic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final progress = ref.watch(
      topicProgressProvider.select((a) => a.valueOrNull?[topic.id]),
    );
    final notifier = ref.read(topicProgressProvider.notifier);
    final due = progress?.isDue(today) ?? false;

    Future<void> run(Future<void> Function() action) async {
      final navigator = Navigator.of(context);
      await action();
      navigator.pop();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.screen, Gap.sm, Gap.screen, Gap.xl),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(topic.name, style: context.text.headlineMedium),
            const SizedBox(height: Gap.xs),
            SubjectTag(topic.section),
            const SizedBox(height: Gap.lg),
            Text(describeTopic(progress, today), style: context.text.bodyLarge),
            const SizedBox(height: Gap.md),
            RevisionLadder(progress: progress, showLabels: true),
            const SizedBox(height: Gap.xl),
            if (due) ...[
              FilledButton(
                onPressed: () =>
                    run(() => notifier.review(topic.id, good: true)),
                child: const Text('Revised: it went well'),
              ),
              const SizedBox(height: Gap.sm),
              OutlinedButton(
                onPressed: () =>
                    run(() => notifier.review(topic.id, good: false)),
                child: const Text('Needs more work'),
              ),
            ] else
              FilledButton(
                onPressed: () => run(() => notifier.markStudied(topic.id)),
                child: Text(progress == null
                    ? 'Mark as studied today'
                    : 'Studied again today'),
              ),
            if (progress != null) ...[
              const SizedBox(height: Gap.xs),
              TextButton(
                onPressed: () async {
                  final navigator = Navigator.of(context);
                  final ok = await confirmDialog(
                    context,
                    title: 'Remove progress?',
                    message: '"${topic.name}" goes back to Not started and '
                        'its revisions are cancelled.',
                    confirmLabel: 'Remove',
                    destructive: true,
                  );
                  if (!ok) return;
                  await notifier.reset(topic.id);
                  navigator.pop();
                },
                style: TextButton.styleFrom(foregroundColor: context.pal.danger),
                child: const Text('Remove progress'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
