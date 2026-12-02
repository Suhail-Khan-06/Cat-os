import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/time/day_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../settings/app_settings.dart';
import '../settings/exam_date_picker.dart';
import '../settings/settings_provider.dart';
import '../settings/settings_screen.dart';
import '../shell/shell_provider.dart';
import '../stats/stats_provider.dart';
import '../stats/study_stats.dart';
import '../syllabus/syllabus_view.dart';
import '../syllabus/topic_progress.dart';
import '../syllabus/topic_provider.dart';
import '../tasks/tasks_provider.dart';
import '../timer/timer_provider.dart';

/// "What should I study next?" One hero (today's focus time and the Start
/// slab), then what is due, then the week.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final today = ref.watch(todayProvider);
    final statsAsync = ref.watch(statsProvider);

    return SafeArea(
      bottom: false,
      child: ContentColumn(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
              Gap.screen, Gap.sm, Gap.screen, Gap.xxl),
          children: [
            _Header(name: settings.name),
            _ExamLine(settings: settings, today: today),
            const SizedBox(height: Gap.xl),
            statsAsync.when(
              loading: () => const SizedBox(
                height: 220,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => const LoadError('your study data'),
              data: (stats) => _Hero(stats: stats, settings: settings),
            ),
            const _RevisionSection(),
            const _TasksSection(),
            statsAsync.maybeWhen(
              data: (stats) => _WeekSection(stats: stats, settings: settings),
              orElse: () => const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = greetingFor(now);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  name.isEmpty ? greeting : '$greeting, $name',
                  style: context.text.headlineLarge,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(DateFormat('EEEE d MMMM').format(now),
                  style: context.text.bodySmall),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Settings',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
          ),
          icon: const Icon(Icons.settings_outlined),
        ),
      ],
    );
  }
}

/// Exam countdown as one tappable line (no card).
class _ExamLine extends ConsumerWidget {
  const _ExamLine({required this.settings, required this.today});
  final AppSettings settings;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = settings.daysToExam(today);
    final String label;
    final String semantic;
    if (days == null) {
      label = 'Set your CAT date';
      semantic = 'Set your CAT exam date';
    } else if (days < 0) {
      label = 'Your CAT date has passed. Set the next one';
      semantic = label;
    } else if (days == 0) {
      label = 'CAT is today';
      semantic = label;
    } else {
      final date = DateFormat('d MMM yyyy').format(settings.examDate!);
      label = '$days ${days == 1 ? 'day' : 'days'} to CAT  ·  $date';
      semantic = '$days days to CAT on $date. Change the date.';
    }
    return Semantics(
      button: true,
      label: semantic,
      excludeSemantics: true,
      onTap: () => pickExamDate(context, ref),
      child: InkWell(
        onTap: () => pickExamDate(context, ref),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            style: context.text.labelMedium!.copyWith(
              color: days == null || days < 0 ? context.pal.mark : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _Hero extends ConsumerWidget {
  const _Hero({required this.stats, required this.settings});
  final StudyStats stats;
  final AppSettings settings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final timer = ref.watch(timerProvider);
    final setup = ref.watch(focusSetupProvider);
    final target = settings.dailyTargetSeconds;
    final done = stats.todaySeconds;
    final progress = target <= 0 ? 0.0 : done / target;
    final remaining = target - done;
    final neglected = stats.mostNeglectedSection();

    final summary = remaining > 0
        ? '${formatDuration(remaining)} to your ${formatDuration(target)} target'
        : 'Target reached';

    Future<void> start() async {
      final shell = ref.read(shellIndexProvider.notifier);
      if (!timer.isActive) {
        await ref.read(timerProvider.notifier).start(
              subject: setup.subject,
              goalSeconds: setup.goalMinutes * 60,
            );
      }
      shell.go(AppTab.focus);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Focus time today: ${formatDuration(done)}. $summary.',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Focus today', style: context.text.bodySmall),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(formatDuration(done),
                    style: context.text.displayMedium),
              ),
              const SizedBox(height: Gap.md),
              Ruler(progress: progress, height: 32),
              const SizedBox(height: Gap.sm),
              Text(
                summary,
                style: context.text.bodyMedium!.copyWith(
                  color: remaining > 0 ? p.textMuted : p.success,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Gap.lg),
        PrimarySlab(
          label: timer.isActive
              ? 'Open running session'
              : 'Start ${setup.subject.shortName}',
          caption: timer.isActive
              ? null
              : (setup.goalMinutes == 0
                  ? 'No time goal'
                  : '${setup.goalMinutes} min session'),
          icon: timer.isActive ? Icons.timer_outlined : Icons.play_arrow_rounded,
          onPressed: start,
        ),
        if (!timer.isActive) ...[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton(
                onPressed: () =>
                    ref.read(shellIndexProvider.notifier).go(AppTab.focus),
                child: const Text('Change subject or goal'),
              ),
              if (neglected != null && neglected != setup.subject)
                TextButton(
                  onPressed: () =>
                      ref.read(focusSetupProvider.notifier).setSubject(neglected),
                  child: Text('Least time this week: ${neglected.shortName}'),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _RevisionSection extends ConsumerWidget {
  const _RevisionSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueTopicsProvider);
    final today = ref.watch(todayProvider);
    final shown = due.take(3).toList();

    Future<void> review(DueTopic item, bool good) async {
      await ref
          .read(topicProgressProvider.notifier)
          .review(item.topic.id, good: good);
      if (!context.mounted) return;
      final next = ref.read(topicProgressProvider).valueOrNull?[item.topic.id];
      showMessage(
        context,
        '${item.topic.name}: ${describeTopic(next, today).toLowerCase()}',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          due.isEmpty ? 'Revision' : 'Revise today',
          actionLabel: due.length > 3 ? 'All ${due.length}' : 'Syllabus',
          onAction: () => openSyllabus(ref),
        ),
        if (due.isEmpty)
          ListRow(
            title: 'Nothing to revise today',
            subtitle: 'Topics you mark as studied come back after '
                '${kRevisionIntervalsDays.join(', ')} days.',
            trailing: Icon(Icons.chevron_right_rounded,
                color: context.pal.textMuted),
            onTap: () => openSyllabus(ref),
          )
        else
          for (final item in shown)
            ListRow(
              title: item.topic.name,
              subtitle: describeTopic(item.progress, today),
              leading: SubjectMark(item.topic.section),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Needs more work: ${item.topic.name}',
                    onPressed: () => review(item, false),
                    icon: const Icon(Icons.replay_rounded),
                  ),
                  IconButton(
                    tooltip: 'Revised: ${item.topic.name}',
                    onPressed: () => review(item, true),
                    icon: Icon(Icons.check_rounded, color: context.pal.mark),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _TasksSection extends ConsumerWidget {
  const _TasksSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tasks = ref.watch(tasksProvider);
    void openPlan() => ref.read(shellIndexProvider.notifier).go(AppTab.plan);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tasks.maybeWhen(
          data: (state) => SectionTitle(
            'Tasks',
            actionLabel: state.today.isEmpty ? 'Add' : 'Plan',
            onAction: () {
              ref.read(planViewProvider.notifier).show(PlanView.tasks);
              openPlan();
            },
          ),
          orElse: () => const SectionTitle('Tasks'),
        ),
        tasks.when(
          loading: () => const SizedBox(height: 56),
          error: (e, _) => const LoadError('tasks'),
          data: (state) {
            if (state.today.isEmpty) {
              return ListRow(
                title: 'Nothing planned for today',
                subtitle: 'Add one or two tasks to anchor your day.',
                onTap: () {
                  ref.read(planViewProvider.notifier).show(PlanView.tasks);
                  openPlan();
                },
              );
            }
            final shown = state.today.take(4).toList();
            return Column(
              children: [
                for (final t in shown)
                  ListRow(
                    title: t.title,
                    titleStyle: context.text.titleMedium!.copyWith(
                      decoration: t.done ? TextDecoration.lineThrough : null,
                      color: t.done ? context.pal.textFaint : null,
                    ),
                    leading: SquareCheck(
                      value: t.done,
                      label: t.title,
                      onChanged: () =>
                          ref.read(tasksProvider.notifier).toggle(t),
                    ),
                  ),
                if (state.today.length > shown.length)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.sm),
                    child: Text(
                      '+${state.today.length - shown.length} more in Plan',
                      style: context.text.bodySmall,
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WeekSection extends StatelessWidget {
  const _WeekSection({required this.stats, required this.settings});
  final StudyStats stats;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final week = stats.lastDays(7);
    final weekTotal = week.fold<int>(0, (a, b) => a + b);
    final labels = [
      for (var i = 6; i >= 0; i--)
        DateFormat('EEE').format(addDays(stats.today, -i)),
    ];
    final streak = stats.currentStreak;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('This week'),
        MetricRow(metrics: [
          Metric(
            value: formatDuration(weekTotal),
            label: 'focus, last 7 days',
          ),
          Metric(
            value: '${stats.daysStudiedInLast(7)} of 7',
            label: 'days studied',
          ),
          Metric(
            value: '$streak ${streak == 1 ? 'day' : 'days'}',
            label: stats.bestStreak > streak
                ? 'streak, best ${stats.bestStreak}'
                : 'streak',
          ),
        ]),
        const SizedBox(height: Gap.lg),
        BarChart(
          values: week.map((s) => s / 3600).toList(),
          labels: labels,
          height: 150,
          targetValue: settings.dailyTargetSeconds / 3600,
          targetLabel: 'target ${formatDuration(settings.dailyTargetSeconds)}',
          formatAxis: formatAxisHours,
          semanticLabel: 'Study hours per day for the last seven days: '
              '${week.map(formatDuration).join(', ')}. '
              'Daily target ${formatDuration(settings.dailyTargetSeconds)}.',
        ),
      ],
    );
  }
}
