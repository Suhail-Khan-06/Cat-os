import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../providers/goals_provider.dart';

/// New feature: "where do my goals save?" Since goals can no longer be
/// deleted, this is a genuine permanent record -- every day, every goal,
/// completed or not -- plus a goal-completion streak distinct from the
/// study streak.
class GoalHistoryScreen extends ConsumerWidget {
  const GoalHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final historyAsync = ref.watch(goalHistoryProvider);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text('Goal History', style: GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: historyAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const SizedBox.shrink(),
          data: (history) {
            if (history.days.isEmpty) {
              return EmptyStateWidget(
                icon: Icons.history_rounded,
                title: 'No goals logged yet',
                subtitle: 'Every day\'s goals will show up here\nonce you start logging them.',
              );
            }

            return ListView(
              padding: const EdgeInsets.all(AppSpacing.base),
              children: [
                _GoalHistoryStatsCard(history: history),
                const SizedBox(height: AppSpacing.lg),
                ...history.days.map((day) => _GoalDayCard(day: day)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _GoalHistoryStatsCard extends StatelessWidget {
  final GoalHistory history;
  const _GoalHistoryStatsCard({required this.history});

  @override
  Widget build(BuildContext context) {
    final ratePercent = (history.allTimeCompletionRate * 100).round();

    return ColorCard(
      color: AppColors.cardGreen,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                     Icon(Icons.local_fire_department_rounded, size: 18, color: AppColors.warning),
                    const SizedBox(width: 4),
                    Text(
                      '${history.completionStreak}',
                      style: GoogleFonts.dmSans(fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                Text(
                  'day streak — every goal done',
                  style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 36, color: AppColors.borderDefault),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.base),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$ratePercent%',
                    style: GoogleFonts.dmSans(
                        fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.accentPrimary),
                  ),
                  Text(
                    'all-time completion rate',
                    style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalDayCard extends StatelessWidget {
  final GoalDaySummary day;
  const _GoalDayCard({required this.day});

  String _dateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(date).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat('MMM d, yyyy').format(date);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.base),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.base),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _dateLabel(day.day),
                    style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
                if (day.allCompleted)
                   Icon(Icons.celebration_rounded, size: 16, color: AppColors.success),
                const SizedBox(width: 4),
                Text(
                  '${day.completedCount}/${day.totalCount}',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: day.allCompleted ? AppColors.success : AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            ...day.goals.map((goal) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Icon(
                      goal.completed ? Icons.check_circle : Icons.radio_button_unchecked,
                      size: 14,
                      color: goal.completed ? AppColors.success : AppColors.textTertiary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        goal.title,
                        style: GoogleFonts.dmSans(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                          decoration: goal.completed ? TextDecoration.lineThrough : null,
                          decorationColor: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
