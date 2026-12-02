import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../../core/time/day_utils.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../sessions/session_history_screen.dart';
import '../settings/settings_provider.dart';
import 'stats_provider.dart';
import 'study_stats.dart';

/// "Where is my study time going?" A period selector drives the chart and the
/// section balance; consistency and history sit below.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});

  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int _range = 7;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(statsProvider);
    final target = ref.watch(settingsProvider.select((s) => s.dailyTargetSeconds));

    return SafeArea(
      bottom: false,
      child: ContentColumn(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => const LoadError('your stats'),
          data: (stats) => ListView(
            padding: const EdgeInsets.fromLTRB(
                Gap.screen, 0, Gap.screen, Gap.xxl),
            children: [
              const ScreenTitle('Stats'),
              if (stats.sessionCount == 0)
                const EmptyState(
                  title: 'No sessions yet',
                  message: 'Finish a focus session and your time, streak and '
                      'section balance will appear here.',
                )
              else ...[
                MetricRow(metrics: [
                  Metric(
                      value: formatDuration(stats.totalSeconds),
                      label: 'total focus'),
                  Metric(value: '${stats.sessionCount}', label: 'sessions'),
                  Metric(
                    value: '${stats.currentStreak}d',
                    label: 'streak, best ${stats.bestStreak}d',
                  ),
                ]),
                const SizedBox(height: Gap.xl),
                SegmentBar<int>(
                  options: const [
                    (7, '7 days'),
                    (30, '30 days'),
                    (90, '90 days'),
                  ],
                  value: _range,
                  onChanged: (v) => setState(() => _range = v),
                ),
                const SizedBox(height: Gap.lg),
                _RangeChart(stats: stats, range: _range, targetSeconds: target),
                const SectionTitle('Section balance'),
                _SubjectSplit(stats: stats, days: _range),
                const SectionTitle('Consistency'),
                StudyHeatmap(
                  secondsByDay: stats.secondsByDay,
                  today: stats.today,
                  targetSeconds: target,
                ),
                const SizedBox(height: Gap.xl),
                ListRow(
                  title: 'All sessions',
                  subtitle: 'Every saved session, newest first',
                  leading: const Icon(Icons.history_rounded),
                  trailing: Icon(Icons.chevron_right_rounded,
                      color: context.pal.textMuted),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                        builder: (_) => const SessionHistoryScreen()),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RangeChart extends StatelessWidget {
  const _RangeChart({
    required this.stats,
    required this.range,
    required this.targetSeconds,
  });

  final StudyStats stats;
  final int range;
  final int targetSeconds;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final List<int> seconds;
    final List<String> labels;
    final int every;
    final String caption;
    final double targetHours;

    if (range <= 7) {
      seconds = stats.lastDays(7);
      labels = [
        for (var i = 6; i >= 0; i--)
          DateFormat('EEE').format(addDays(stats.today, -i)),
      ];
      every = 1;
      caption = 'Hours per day';
      targetHours = targetSeconds / 3600;
    } else if (range <= 30) {
      seconds = stats.lastDays(30);
      labels = [
        for (var i = 29; i >= 0; i--) '${addDays(stats.today, -i).day}',
      ];
      every = 5;
      caption = 'Hours per day';
      targetHours = targetSeconds / 3600;
    } else {
      seconds = stats.lastWeeks(13);
      labels = [
        for (var w = 12; w >= 0; w--)
          DateFormat('d/M').format(addDays(startOfWeek(stats.today), -7 * w)),
      ];
      every = 3;
      caption = 'Hours per week, last 13 weeks';
      targetHours = targetSeconds * 7 / 3600;
    }

    final total = stats.secondsInLast(range);
    final daysStudied = stats.daysStudiedInLast(range);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(caption, style: context.text.bodySmall),
        const SizedBox(height: Gap.sm),
        BarChart(
          values: [for (final s in seconds) s / 3600.0],
          labels: labels,
          labelEvery: every,
          height: 170,
          targetValue: targetHours,
          targetLabel: range > 30 ? 'weekly target' : 'daily target',
          formatAxis: formatAxisHours,
          semanticLabel: '$caption, last $range days. '
              '${formatDuration(total)} in total, studied on $daysStudied days.',
        ),
        const SizedBox(height: Gap.md),
        Text(
          '${formatDuration(total)} in the last $range days, studied on '
          '$daysStudied of $range days',
          style: context.text.bodyMedium!.copyWith(color: p.textMuted),
        ),
      ],
    );
  }
}

class _SubjectSplit extends StatelessWidget {
  const _SubjectSplit({required this.stats, required this.days});
  final StudyStats stats;
  final int days;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final totals = stats.subjectSeconds(days);
    final sum = totals.values.fold<int>(0, (a, b) => a + b);
    if (sum == 0) {
      return Text('No sessions in the last $days days.',
          style: context.text.bodyMedium);
    }
    final neglected = stats.mostNeglectedSection(days: days);
    final shown = [
      for (final s in CatSubject.values)
        if (totals[s]! > 0 || CatSubject.sections.contains(s)) s,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ShareBar(
          segments: [for (final s in shown) (p.subject(s), totals[s]! / sum)],
          semanticLabel: 'Share of focus time by section, last $days days: '
              '${shown.map((s) => '${s.shortName} ${(totals[s]! * 100 / sum).round()} percent').join(', ')}',
        ),
        const SizedBox(height: Gap.sm),
        for (final s in shown)
          ListRow(
            title: s.fullName,
            titleStyle: context.text.titleSmall,
            leading: SubjectMark(s, size: 12),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(formatDuration(totals[s]!), style: numberStyle(context, size: 22)),
                SizedBox(
                  width: 52,
                  child: Text(
                    '${(totals[s]! * 100 / sum).round()}%',
                    textAlign: TextAlign.end,
                    style: context.text.bodySmall,
                  ),
                ),
              ],
            ),
            semanticLabel: '${s.fullName}: ${formatDuration(totals[s]!)}, '
                '${(totals[s]! * 100 / sum).round()} percent',
          ),
        if (neglected != null)
          Padding(
            padding: const EdgeInsets.only(top: Gap.sm),
            child: Text(
              '${neglected.shortName} has had the least time in the last $days days.',
              style: context.text.bodyMedium!.copyWith(color: p.textMuted),
            ),
          ),
      ],
    );
  }
}
