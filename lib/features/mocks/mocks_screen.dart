import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/common.dart';
import 'mock_form_screen.dart';
import 'mock_insights.dart';
import 'mock_test.dart';
import 'mocks_provider.dart';

/// "Am I improving?" The latest result first, then the trend, the section
/// comparison and the full list. Everything shown comes from entered mocks;
/// nothing is predicted.
class MocksScreen extends ConsumerWidget {
  const MocksScreen({super.key});

  void _openForm(BuildContext context, [MockTest? existing]) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => MockFormScreen(existing: existing),
    ));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(mocksProvider);

    return SafeArea(
      bottom: false,
      child: ContentColumn(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => const LoadError('your mocks'),
          data: (mocks) => ListView(
            padding: const EdgeInsets.fromLTRB(
                Gap.screen, 0, Gap.screen, Gap.xxl),
            children: [
              ScreenTitle(
                'Mocks',
                trailing: FilledButton.icon(
                  onPressed: () => _openForm(context),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Log mock'),
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
                ),
              ),
              if (mocks.isEmpty)
                EmptyState(
                  title: 'No mocks logged yet',
                  message: 'Log each mock\'s scores and what went wrong. CAT OS '
                      'turns them into a trend and shows your weakest section.',
                  actionLabel: 'Log your first mock',
                  onAction: () => _openForm(context),
                )
              else ...[
                _Overview(mocks: mocks),
                const SectionTitle('All mocks'),
                for (final m in mocks)
                  _MockRow(
                    mock: m,
                    onEdit: () => _openForm(context, m),
                    onDelete: () async {
                      // Held now: Undo may be tapped after this view is gone.
                      final notifier = ref.read(mocksProvider.notifier);
                      await notifier.remove(m.id);
                      if (!context.mounted) return;
                      showMessage(
                        context,
                        '"${m.name}" deleted',
                        actionLabel: 'Undo',
                        onAction: () => notifier.restore(m),
                      );
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.mocks});
  final List<MockTest> mocks;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final insights = MockInsights.compute(mocks);
    final latest = insights.latest!;

    // Oldest -> newest for the chart.
    final chronological = mocks.reversed.toList();
    final percentiles = chronological.map((m) => m.percentile).toList();
    final totals = chronological.map((m) => m.effectiveTotal).toList();
    final hasPercentileTrend = percentiles.whereType<double>().length >= 2;
    final hasTotalTrend = totals.whereType<double>().length >= 2;
    final windowN = mocks.length < MockInsights.window
        ? mocks.length
        : MockInsights.window;

    // Headline: the score if there is one, else the percentile.
    final latestTotal = latest.effectiveTotal;
    final headline = latestTotal != null
        ? formatScore(latestTotal)
        : (latest.percentile != null ? formatScore(latest.percentile!) : 'n/a');
    final headlineLabel = latestTotal != null
        ? 'score, ${latest.name}'
        : 'percentile, ${latest.name}';

    String? deltaText;
    Color deltaColor = p.textMuted;
    if (insights.percentileDelta != null) {
      final d = insights.percentileDelta!;
      deltaText = 'Percentile ${d >= 0 ? 'up' : 'down'} ${formatScore(d.abs())} '
          'since the previous mock';
      deltaColor = d >= 0 ? p.success : p.danger;
    } else if (insights.totalDelta != null) {
      final d = insights.totalDelta!;
      deltaText = 'Score ${d >= 0 ? 'up' : 'down'} ${formatScore(d.abs())} '
          'since the previous mock';
      deltaColor = d >= 0 ? p.success : p.danger;
    }

    final weakest = insights.weakestSection;
    final lines = <String>[
      if (weakest != null)
        '${weakest.shortName} is your weakest section over your last '
            '$windowN ${windowN == 1 ? 'mock' : 'mocks'} (average '
            '${formatScore(insights.sectionAverages[weakest]!)}).',
      if (insights.topTags.isNotEmpty)
        'Most common issue lately: ${insights.topTags.first.key.toLowerCase()} '
            '(${insights.topTags.first.value} of your last $windowN).',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Latest mock ${latest.name}: $headline. ${deltaText ?? ''}',
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(headline, style: context.text.displayMedium),
              ),
              Text(headlineLabel, style: context.text.bodySmall),
              if (deltaText != null) ...[
                const SizedBox(height: Gap.xs),
                Text(
                  deltaText,
                  style: context.text.labelMedium!.copyWith(color: deltaColor),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Gap.lg),
        MetricRow(metrics: [
          Metric(
            value: latest.percentile == null
                ? 'n/a'
                : formatScore(latest.percentile!),
            label: 'latest percentile',
          ),
          Metric(
            value: insights.bestPercentile == null
                ? 'n/a'
                : formatScore(insights.bestPercentile!),
            label: 'best percentile',
          ),
          Metric(value: '${insights.count}', label: 'mocks logged'),
        ]),
        SectionTitle(hasPercentileTrend || !hasTotalTrend
            ? 'Percentile trend'
            : 'Score trend'),
        if (hasPercentileTrend || hasTotalTrend)
          TrendLineChart(
            values: hasPercentileTrend ? percentiles : totals,
            format: formatScore,
            xLabels: [
              for (final m in chronological) DateFormat('d MMM').format(m.takenOn),
            ],
            semanticLabel: hasPercentileTrend
                ? 'Percentile across your mocks, oldest to newest'
                : 'Score across your mocks, oldest to newest',
          )
        else
          Text(
            mocks.length < 2
                ? 'Log one more mock to see a trend.'
                : 'Add percentiles or scores to at least two mocks to see a trend.',
            style: context.text.bodyMedium!.copyWith(color: p.textMuted),
          ),
        if (insights.sectionAverages.isNotEmpty) ...[
          SectionTitle('Sections, average of last $windowN'),
          _SectionBars(insights: insights),
        ],
        if (lines.isNotEmpty) ...[
          const SectionTitle('Read-out'),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.sm),
              child: Text(l, style: context.text.bodyLarge),
            ),
        ],
      ],
    );
  }
}

/// One row per section: shape and name, a bar proportional to the best
/// average, and the number. Negative averages show the number with no bar.
class _SectionBars extends StatelessWidget {
  const _SectionBars({required this.insights});
  final MockInsights insights;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final avg = insights.sectionAverages;
    final maxPos = avg.values.fold<double>(0, (a, b) => b > a ? b : a);
    final weakest = insights.weakestSection;

    return Column(
      children: [
        for (final s in CatSubject.sections)
          if (avg[s] != null)
            Semantics(
              label: '${s.fullName}: average ${formatScore(avg[s]!)}'
                  '${s == weakest ? ', your weakest section' : ''}',
              excludeSemantics: true,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: Row(
                  children: [
                    SizedBox(
                      width: 76,
                      child: SubjectTag(s),
                    ),
                    Expanded(
                      child: LayoutBuilder(builder: (context, c) {
                        final frac =
                            maxPos <= 0 ? 0.0 : (avg[s]! / maxPos).clamp(0.0, 1.0);
                        return Container(
                          height: 12,
                          alignment: Alignment.centerLeft,
                          color: p.raised,
                          child: Container(
                            width: c.maxWidth * frac,
                            color: p.subject(s),
                          ),
                        );
                      }),
                    ),
                    SizedBox(
                      width: 64,
                      child: Text(
                        formatScore(avg[s]!),
                        textAlign: TextAlign.end,
                        style: numberStyle(context, size: 22),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        if (weakest != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Weakest: ${weakest.shortName}',
                style: context.text.bodySmall),
          ),
      ],
    );
  }
}

class _MockRow extends StatelessWidget {
  const _MockRow({
    required this.mock,
    required this.onEdit,
    required this.onDelete,
  });

  final MockTest mock;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final total = mock.effectiveTotal;
    final sections = <String>[
      for (final s in const [CatSubject.varc, CatSubject.dilr, CatSubject.qa])
        if (mock.sectionScore(s) != null)
          '${s.shortName} ${formatScore(mock.sectionScore(s)!)}',
    ];
    final subtitle = [
      DateFormat('d MMM yyyy').format(mock.takenOn),
      if (sections.isNotEmpty) sections.join('  '),
      if (mock.tags.isNotEmpty) mock.tags.join(', '),
    ].join('  ·  ');

    return ListRow(
      title: mock.name,
      subtitle: subtitle,
      onTap: onEdit,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (total != null)
                Text(formatScore(total), style: numberStyle(context, size: 26)),
              if (mock.percentile != null)
                Text('${formatScore(mock.percentile!)} percentile',
                    style: context.text.bodySmall!.copyWith(color: p.mark)),
            ],
          ),
          PopupMenuButton<String>(
            tooltip: 'More for ${mock.name}',
            icon: Icon(Icons.more_vert, color: p.textMuted),
            onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: Text('Edit')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ],
      ),
    );
  }
}
