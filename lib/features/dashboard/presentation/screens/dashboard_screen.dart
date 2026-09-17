import 'package:cat_os/features/analytics/providers/analytics_provider.dart';
import 'package:cat_os/features/dashboard/providers/dashboard_filter_provider.dart';
import 'package:cat_os/features/timer/presentation/screens/session_history_screen.dart';
import 'package:cat_os/features/dashboard/providers/dashboard_provider.dart';
import 'package:cat_os/features/timer/providers/timer_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../timer/providers/session_provider.dart';
import '../../../goals/providers/goals_provider.dart';
import '../../providers/cat_countdown_provider.dart';
import '../../../shell/presentation/screens/shell_screen.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/profile_provider.dart';
import '../../../more/presentation/screens/notifications_screen.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _staggerController;
  late List<Animation<double>> _itemAnimations;

  static const _itemCount = 6;

  @override
  void initState() {
    super.initState();
    _staggerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _itemAnimations = List.generate(_itemCount, (i) {
      final start = i * 0.12;
      final end = start + 0.5;
      return CurvedAnimation(
        parent: _staggerController,
        curve: Interval(start, end, curve: AppCurves.enter),
      );
    });

    _staggerController.forward();
  }

  @override
  void dispose() {
    _staggerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final greeting = _getGreeting(now.hour);
    final dateStr = DateFormat('EEEE, MMM d').format(now);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── App Bar ──────────────────────────────────────────────
            SliverToBoxAdapter(
              child: _buildAppBar(context, ref, greeting, dateStr),
            ),

            // ── Filter Chips ─────────────────────────────────────────
            SliverToBoxAdapter(
              child: _FadeSlideItem(
                animation: _itemAnimations[0],
                child: const _FilterChips(),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.base)),

            // ── Swipeable Hero Deck (Countdown + Today) ──────────────
            SliverToBoxAdapter(
              child: _FadeSlideItem(
                animation: _itemAnimations[1],
                child: const Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: AppSpacing.base,
                  ),
                  child: _HeroDeck(),
                ),
              ),
            ),

            // ── Quick Stats Grid ─────────────────────────────────────
            SliverToBoxAdapter(
              child: _FadeSlideItem(
                animation: _itemAnimations[2],
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: _QuickStatsGrid(),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),

            // ── Study Distribution ─────────────────────
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.base,
                ),
                child: _StudyDistributionCard(),
              ),
            ),

            const SliverToBoxAdapter(
              child: SizedBox(height: AppSpacing.xl),
            ),

            // ── Section: Recent Sessions ─────────────────────────────
            SliverToBoxAdapter(
              child: _FadeSlideItem(
                animation: _itemAnimations[3],
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: SectionHeader(
                    title: 'Recent Sessions',
                    actionLabel: 'View all',
                    onAction: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SessionHistoryScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.md)),

            // ── Session Cards (colored) ───────────────────────────────
            SliverToBoxAdapter(
              child: _FadeSlideItem(
                animation: _itemAnimations[4],
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: _SessionCards(),
                ),
              ),
            ),

            const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.massive)),
          ],
        ),
      ),
    );
  }

  Widget _buildAppBar(BuildContext context, WidgetRef ref, String greeting, String dateStr) {
    final profile = ref.watch(profileProvider);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.lg,
        AppSpacing.base,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 42,
            height: 42,
            decoration:  BoxDecoration(
              color: AppColors.cardPurple,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                profile.initial,
                style: GoogleFonts.dmSans(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: GoogleFonts.dmSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textTertiary,
                  ),
                ),
                Text(
                  dateStr,
                  style: GoogleFonts.dmSans(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          // Bug 1.3: the bell used to have no action at all. It now opens
          // real notification settings instead of being a dead icon.
          GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsScreen()),
              );
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.bgCard,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child:  Icon(
                Icons.notifications_none_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getGreeting(int hour) {
    if (hour < 12) return 'Good morning 👋';
    if (hour < 17) return 'Good afternoon 👋';
    return 'Good evening 👋';
  }
}

class _FilterChips extends ConsumerWidget {
  const _FilterChips();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(dashboardFilterProvider);

    final labels = [
      'All',
      'QA',
      'VARC',
      'DILR',
    ];

    return SizedBox(
      height: 38,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.sm),
        itemBuilder: (_, i) => AppChip(
          label: labels[i],
          isSelected: selected == labels[i],
          onTap: () {
            ref.read(dashboardFilterProvider.notifier).state = labels[i];
          },
        ),
      ),
    );
  }
}

class _TodayCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final studiedSecondsAsync = ref.watch(todayStudySecondsProvider);
    final streakAsync = ref.watch(streakProvider);

    final targetSeconds = ref.watch(appSettingsProvider).dailyTargetSeconds;

    return studiedSecondsAsync.when(
      loading: () =>  ColorCard(
        color: AppColors.cardPurple,
        child: SizedBox(
          height: 140,
          child: Center(
            child: CircularProgressIndicator(),
          ),
        ),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (studiedSeconds) {
        final timerState = ref.watch(timerProvider);

        final totalSeconds = studiedSeconds +
            ((timerState.isRunning || timerState.isPaused)
                ? timerState.elapsedSeconds
                : 0);
        final progress = (totalSeconds / targetSeconds).clamp(0.0, 1.0);

        final studiedHours = totalSeconds ~/ 3600;
        final studiedMins = (totalSeconds % 3600) ~/ 60;
        final targetHours = targetSeconds ~/ 3600;

        return ColorCard(
          color: AppColors.cardPurple,
          padding: const EdgeInsets.all(
            AppSpacing.xl,
          ),
          child: Row(
            children: [
              ProgressRing(
                progress: progress,
                size: 90,
                strokeWidth: 7,
                progressColor: AppColors.accentPrimary,
                trackColor: Colors.white.withValues(alpha: 0.5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${(progress * 100).toInt()}%',
                      style: GoogleFonts.dmSans(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'done',
                      style: GoogleFonts.dmSans(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(
                width: AppSpacing.xl,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Today's Focus",
                      style: GoogleFonts.dmSans(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.3,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(
                      height: AppSpacing.xs,
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${studiedHours}h ${studiedMins}m',
                          style: GoogleFonts.dmSans(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(
                          width: 6,
                        ),
                        Padding(
                          padding: const EdgeInsets.only(
                            bottom: 4,
                          ),
                          child: Text(
                            '/ ${targetHours}h',
                            style: GoogleFonts.dmSans(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(
                      height: AppSpacing.sm,
                    ),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.5),
                            borderRadius: BorderRadius.circular(
                              AppRadius.full,
                            ),
                          ),
                          child: Text(
                            totalSeconds == 0 ? 'Start a session' : 'Keep going',
                            style: GoogleFonts.dmSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.accentPrimary,
                            ),
                          ),
                        ),
                        // Engagement fix 2.3: streak surfaced right in the
                        // hero card, not buried a scroll away in Analytics.
                        if (streakAsync.valueOrNull != null &&
                            streakAsync.valueOrNull! > 0) ...[
                          const SizedBox(width: AppSpacing.xs),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.5),
                              borderRadius: BorderRadius.circular(
                                AppRadius.full,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                 Icon(
                                  Icons.local_fire_department_rounded,
                                  size: 12,
                                  color: AppColors.warning,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  'Day ${streakAsync.valueOrNull}',
                                  style: GoogleFonts.dmSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _QuickStatsGrid extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);

    final streakAsync = ref.watch(streakProvider);
    final sessionsAsync = ref.watch(todaySessionCountProvider);
    final totalHoursAsync = ref.watch(todayStudySecondsProvider);
    final totalGoals = ref.watch(totalGoalsCountProvider);
    final completedGoals = ref.watch(completedGoalsCountProvider);

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: AppSpacing.sm,
      crossAxisSpacing: AppSpacing.sm,
      childAspectRatio: 1.45,
      children: [
        streakAsync.when(
          loading: () =>  StatCard(
            label: 'Study Streak',
            value: '...',
            icon: Icons.local_fire_department_rounded,
            iconColor: AppColors.warning,
            cardColor: AppColors.cardYellow,
          ),
          error: (_, __) =>  StatCard(
            label: 'Study Streak',
            value: '-',
            icon: Icons.local_fire_department_rounded,
            iconColor: AppColors.warning,
            cardColor: AppColors.cardYellow,
          ),
          data: (streak) => StatCard(
            label: 'Study Streak',
            value: '$streak day${streak == 1 ? '' : 's'}',
            icon: Icons.local_fire_department_rounded,
            iconColor: AppColors.warning,
            cardColor: AppColors.cardYellow,
          ),
        ),
        sessionsAsync.when(
          loading: () =>  StatCard(
            label: 'Sessions',
            value: '...',
            icon: Icons.play_circle_outline_rounded,
            iconColor: AppColors.accentPrimary,
            cardColor: AppColors.cardPurple,
          ),
          error: (_, __) =>  StatCard(
            label: 'Sessions',
            value: '-',
            icon: Icons.play_circle_outline_rounded,
            iconColor: AppColors.accentPrimary,
            cardColor: AppColors.cardPurple,
          ),
          data: (count) => StatCard(
            label: 'Sessions',
            value: count.toString(),
            icon: Icons.play_circle_outline_rounded,
            iconColor: AppColors.accentPrimary,
            cardColor: AppColors.cardPurple,
          ),
        ),
        StatCard(
          label: 'Goals Today',
          value: '$completedGoals / $totalGoals',
          icon: Icons.check_circle_outline_rounded,
          iconColor: AppColors.success,
          cardColor: AppColors.cardGreen,
        ),
        totalHoursAsync.when(
          loading: () =>  StatCard(
            label: 'Today\'s Study',
            value: '...',
            icon: Icons.schedule_rounded,
            iconColor: AppColors.danger,
            cardColor: AppColors.cardPeach,
          ),
          error: (_, __) =>  StatCard(
            label: 'Today\'s Study',
            value: '-',
            icon: Icons.schedule_rounded,
            iconColor: AppColors.danger,
            cardColor: AppColors.cardPeach,
          ),
          data: (seconds) {
            final liveBonus = (timerState.isRunning || timerState.isPaused)
                ? timerState.elapsedSeconds
                : 0;

            final totalSeconds = seconds + liveBonus;
            String value;

            if (totalSeconds >= 3600) {
              final hours = totalSeconds ~/ 3600;
              final minutes = (totalSeconds % 3600) ~/ 60;
              value = '${hours}h ${minutes}m';
            } else if (totalSeconds >= 60) {
              final minutes = totalSeconds ~/ 60;
              value = '${minutes}m';
            } else {
              value = '${totalSeconds}s';
            }

            return StatCard(
              label: 'Today\'s Study',
              value: value,
              icon: Icons.schedule_rounded,
              iconColor: AppColors.danger,
              cardColor: AppColors.cardPeach,
            );
          },
        ),
      ],
    );
  }
}

class _SessionCards extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessionsAsync = ref.watch(allSessionsProvider);
    final filter = ref.watch(dashboardFilterProvider);
    return sessionsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (sessions) {
        final filtered = sessions
            .where(
              (session) =>
                  session.durationSeconds >= 10 &&
                  (filter == 'All' || session.subject == filter),
            )
            .toList();

        filtered.sort(
          (a, b) => b.startedAt.compareTo(
            a.startedAt,
          ),
        );
        if (filtered.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.timer_outlined,
            title: filter == 'All' ? 'No sessions yet' : 'No $filter sessions',
            subtitle: 'Try selecting another subject\nor start a new session.',
            actionLabel: 'Start session',
            onAction: () {
              ref.read(shellIndexProvider.notifier).state = NavIndex.timer;
            },
          );
        }

        final latestFive = filtered.take(5).toList();

        return Column(
          children: latestFive.map((session) {
            return Padding(
              padding: const EdgeInsets.only(
                bottom: AppSpacing.sm,
              ),
              child: AppCard(
                child: ListTile(
                  leading: CircleAvatar(
                    radius: 8,
                    backgroundColor: _subjectColor(
                      session.subject,
                    ),
                  ),
                  title: Text(
                    session.subject,
                  ),
                  subtitle: Text(
                    _formatDuration(
                      session.durationSeconds,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Color _subjectColor(String subject) {
    switch (subject) {
      case 'QA':
        return AppColors.cardPurple;
      case 'VARC':
        return AppColors.cardGreen;
      case 'DILR':
        return AppColors.cardYellow;
      default:
        return AppColors.cardPeach;
    }
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final remainingSeconds = seconds % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }

    if (minutes > 0) {
      return '${minutes}m';
    }

    return '${remainingSeconds}s';
  }
}

class _StudyDistributionCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final analyticsAsync = ref.watch(
      subjectStudyTimeProvider,
    );

    return analyticsAsync.when(
      loading: () => const Center(
        child: CircularProgressIndicator(),
      ),
      error: (_, __) => const SizedBox.shrink(),
      data: (data) {
        if (data.isEmpty) {
          return const SizedBox.shrink();
        }

        final maxSeconds = data.values.reduce((a, b) => a > b ? a : b);
        final sortedEntries = data.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return AppCard(
          child: Padding(
            padding: const EdgeInsets.all(
              AppSpacing.base,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Study Distribution',
                  style: GoogleFonts.dmSans(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(
                  height: AppSpacing.base,
                ),
                ...sortedEntries.map((entry) {
                  final progress = entry.value / maxSeconds;

                  return Padding(
                    padding: const EdgeInsets.only(
                      bottom: AppSpacing.base,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              entry.key,
                              style: GoogleFonts.dmSans(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              _formatAnalyticsDuration(
                                entry.value,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatAnalyticsDuration(int seconds) {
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

class _FadeSlideItem extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;

  const _FadeSlideItem({required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, child) => Opacity(
        opacity: animation.value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - animation.value)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _HeroDeck extends StatefulWidget {
  const _HeroDeck();

  @override
  State<_HeroDeck> createState() => _HeroDeckState();
}

class _HeroDeckState extends State<_HeroDeck> {
  final _controller = PageController();

  int _page = 0;
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: PageView(
            controller: _controller,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              setState(() {
                _page = index;
              });
            },
            children: [
              const CatCountdownCard(),
              _TodayCard(),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: _page == 0 ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color:
                    _page == 0 ? AppColors.accentPrimary : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            const SizedBox(width: 6),
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: _page == 1 ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color:
                    _page == 1 ? AppColors.accentPrimary : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
    );
  }
}
