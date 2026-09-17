// ignore_for_file: deprecated_member_use

import 'package:cat_os/core/constants/app_constants.dart';
import 'package:cat_os/features/analytics/presentation/widgets/study_heatmap.dart';
import 'package:cat_os/features/analytics/providers/analytics_study_provider.dart';
import 'package:cat_os/features/analytics/providers/analytics_subject_provider.dart';
import 'package:cat_os/features/shell/presentation/screens/shell_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../providers/analytics_period_provider.dart';
import '../../../mocks/presentation/mock_test_screen.dart';
import '../../providers/weak_area_provider.dart';
import '../../../timer/providers/timer_provider.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch the period here so the SectionHeader updates dynamically
    final period = ref.watch(analyticsPeriodProvider);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.base,
                    AppSpacing.lg, AppSpacing.base, AppSpacing.xl),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Analytics',
                          style: GoogleFonts.dmSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Your study insights',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    _AnalyticsPeriodSelector(),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _MockTestsEntryCard(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.base)),

            // New feature (Section 3, top priority): cross-references mock
            // sectional scores with per-subject session time -- two things
            // the app already tracked but never connected to each other.
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _WeakAreaSuggestionCard(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.base)),

            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _WeeklyBarChart(),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: SectionHeader(
                  // Dynamic Title
                  title: period == AnalyticsPeriod.allTime
                      ? 'All-Time by Subject'
                      : period == AnalyticsPeriod.month
                          ? 'This Month by Subject'
                          : 'This Week by Subject',
                  actionLabel: null,
                  onAction: () {},
                ),
              ),
            ),
            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),
            SliverToBoxAdapter(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _SubjectBreakdown(),
              ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(
                height: AppSpacing.xl,
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                ),
                child: SectionHeader(
                  title: 'Study Consistency',
                ),
              ),
            ),
            const SliverToBoxAdapter(
              child: SizedBox(
                height: AppSpacing.md,
              ),
            ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                ),
                child: StudyHeatmap(),
              ),
            ),
            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.massive)),
          ],
        ),
      ),
    );
  }
}

class _WeakAreaSuggestionCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final suggestionAsync = ref.watch(weakAreaSuggestionProvider);
    final suggestion = suggestionAsync.valueOrNull;

    if (suggestion == null) return const SizedBox.shrink();

    final subject = CatSubject.values.firstWhere(
      (s) => s.shortName == suggestion.subject,
      orElse: () => CatSubject.general,
    );

    return ColorCard(
      color: AppColors.cardPeach,
      padding: const EdgeInsets.all(AppSpacing.base),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child:  Icon(Icons.trending_up_rounded, size: 18, color: AppColors.danger),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              suggestion.message,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
                height: 1.4,
              ),
            ),
          ),
          if (suggestion.isActionable) ...[
            const SizedBox(width: AppSpacing.sm),
            GestureDetector(
              onTap: () {
                ref.read(timerProvider.notifier).selectSubject(subject);
                ref.read(shellIndexProvider.notifier).state = NavIndex.timer;
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm, vertical: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
                child: Text(
                  'Start',
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.danger,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MockTestsEntryCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const MockTestScreen()),
        );
      },
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.cardPeach,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child:  Icon(Icons.assignment_outlined,
                size: 20, color: AppColors.danger),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Mock Tests',
                    style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w600)),
                Text('Log scores and track your percentile trend',
                    style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary)),
              ],
            ),
          ),
           Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textTertiary),
        ],
      ),
    );
  }
}

class _WeeklyBarChart extends ConsumerWidget {
  static const _days = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(analyticsPeriodProvider);
    final analyticsAsync = ref.watch(analyticsStudyProvider);

    return analyticsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (values) {
        final totalSeconds = values.fold(0, (sum, v) => sum + v);
        if (period == AnalyticsPeriod.allTime) {
          return ColorCard(
            color: AppColors.cardYellow,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              children: [
                Text(
                  'Total Study Time',
                  style: GoogleFonts.dmSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.base),
                Text(
                  _formatDuration(totalSeconds),
                  style: GoogleFonts.dmSans(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          );
        }

        if (totalSeconds == 0) {
          return EmptyStateWidget(
            icon: Icons.bar_chart_rounded,
            title: 'No study data yet',
            subtitle: 'Complete your first study session\nto unlock analytics.',
            actionLabel: 'Start studying',
            onAction: () {
              ref.read(shellIndexProvider.notifier).state = NavIndex.timer;
            },
          );
        }

        final chartValues =
            period == AnalyticsPeriod.month ? _groupIntoWeeks(values) : values;

        final maxSeconds = chartValues.reduce((a, b) => a > b ? a : b);

        return ColorCard(
          color: AppColors.cardYellow,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    period == AnalyticsPeriod.week
                        ? 'Weekly Hours'
                        : period == AnalyticsPeriod.month
                            ? 'Monthly Hours'
                            : 'All Time Hours',
                    style: GoogleFonts.dmSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatDuration(totalSeconds),
                    style: GoogleFonts.dmSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xl),
              SizedBox(
                height: 120,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: List.generate(chartValues.length, (i) {
                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              height: maxSeconds == 0
                                  ? 4
                                  : (chartValues[i] / maxSeconds) * 50,
                              decoration: BoxDecoration(
                                color: chartValues[i] == 0
                                    ? Colors.white.withValues(alpha: 0.5)
                                    : AppColors.warning,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.xs),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              period == AnalyticsPeriod.month
                                  ? 'W${i + 1}'
                                  : _days[i],
                              style: GoogleFonts.dmSans(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }

    if (minutes > 0) {
      return '${minutes}m';
    }

    return '${seconds}s';
  }

  List<int> _groupIntoWeeks(List<int> dailyValues) {
    final result = <int>[];

    for (int i = 0; i < dailyValues.length; i += 7) {
      int weekTotal = 0;

      for (int j = i; j < i + 7 && j < dailyValues.length; j++) {
        weekTotal += dailyValues[j];
      }

      result.add(weekTotal);
    }

    return result;
  }
}

class _AnalyticsPeriodSelector extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(analyticsPeriodProvider);

    // FIX: Assigned the expression to the `label` variable
    final label = period == AnalyticsPeriod.allTime
        ? 'All Time'
        : period == AnalyticsPeriod.month
            ? 'This Month'
            : 'This Week';

    return PopupMenuButton<AnalyticsPeriod>(
      onSelected: (value) {
        ref
            .read(
              analyticsPeriodProvider.notifier,
            )
            .state = value;
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: AnalyticsPeriod.week,
          child: Text('This Week'),
        ),
        PopupMenuItem(
          value: AnalyticsPeriod.month,
          child: Text('This Month'),
        ),
        PopupMenuItem(
          value: AnalyticsPeriod.allTime,
          child: Text('All Time'),
        ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.cardPurple,
          borderRadius: BorderRadius.circular(
            AppRadius.full,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
             Icon(
              Icons.calendar_month_outlined,
              size: 14,
              color: AppColors.accentPrimary,
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              label,
              style: GoogleFonts.dmSans(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.accentPrimary,
              ),
            ),
            const SizedBox(width: 4),
             Icon(
              Icons.keyboard_arrow_down,
              size: 16,
              color: AppColors.accentPrimary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectBreakdown extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjectTimesAsync = ref.watch(analyticsSubjectStudyProvider);

    return subjectTimesAsync.when(
      loading: () => Column(
        // Bumped to 4 to represent the 4 subjects natively
        children: List.generate(4, (index) {
          return Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ColorCard(
              color: Colors.grey.withValues(alpha: 0.1),
              padding: const EdgeInsets.all(AppSpacing.base),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              height: 14,
                              width: 60,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            Container(
                              height: 14,
                              width: 40,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs + 2),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          child: Container(
                            height: 5,
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (data) {
        if (data.isEmpty) {
          // Nice Empty State UX implemented here
          return const EmptyStateWidget(
            icon: Icons.bar_chart_rounded,
            title: 'No study data',
            subtitle: 'Complete a session to see subject analytics',
          );
        }

        final maxSeconds = data.values.reduce((a, b) => a > b ? a : b);

        final sortedEntries = data.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return Column(
          children: sortedEntries.map((entry) {
            final subject = entry.key;
            final seconds = entry.value;

            final progress = maxSeconds > 0 ? seconds / maxSeconds : 0.0;

            Color cardColor;
            Color accentColor;

            switch (subject) {
              case 'QA':
                cardColor = AppColors.cardPurple;
                accentColor = AppColors.accentPrimary;
                break;
              case 'VARC':
                cardColor = AppColors.cardGreen;
                accentColor = AppColors.success;
                break;
              case 'DILR':
                cardColor = AppColors.cardYellow;
                accentColor = AppColors.warning;
                break;
              default:
                cardColor = AppColors.cardPeach;
                accentColor = AppColors.danger;
            }

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: ColorCard(
                color: cardColor,
                padding: const EdgeInsets.all(AppSpacing.base),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Center(
                        child: Text(
                          subject,
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accentColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                subject,
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                _formatDuration(seconds),
                                style: GoogleFonts.dmSans(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: accentColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.full),
                            child: LinearProgressIndicator(
                              value: progress,
                              backgroundColor: Colors.white.withValues(alpha: 0.5),
                              valueColor: AlwaysStoppedAnimation(accentColor),
                              minHeight: 5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }

    if (minutes > 0) {
      return '${minutes}m';
    }

    return '${seconds}s';
  }
}
