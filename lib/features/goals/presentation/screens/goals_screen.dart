import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/goals_provider.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../data/repositories/goals_repository.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  Future<void> _showAddGoalSheet(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final controller = TextEditingController();

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Add Goal',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: 'Enter goal',
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () async {
                    final title = controller.text.trim();

                    if (title.isEmpty) return;

                    await GoalsRepository().addGoal(title);

                    // FIX ISSUE 2: Guard before invalidating or popping
                    if (!sheetContext.mounted) return;

                    ref.invalidate(goalsProvider);
                    Navigator.pop(sheetContext);
                  },
                  child: const Text('Save Goal'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.base, AppSpacing.lg,
                  AppSpacing.base, AppSpacing.base),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Daily Goals',
                        style: GoogleFonts.dmSans(
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Track what matters today',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => _showAddGoalSheet(context, ref),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.accentPrimary,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accentPrimary.withOpacity(0.30),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Summary bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              child: _GoalSummaryBar(),
            ),

            const SizedBox(height: AppSpacing.xl),

            Expanded(
              child: Consumer(
                builder: (context, ref, _) {
                  final goalsAsync = ref.watch(goalsProvider);

                  return goalsAsync.when(
                    loading: () => const Center(
                      child: CircularProgressIndicator(),
                    ),
                    error: (error, stack) => Center(
                      child: Text(
                        error.toString(),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    data: (goals) {
                      if (goals.isEmpty) {
                        return EmptyStateWidget(
                          icon: Icons.check_circle_outline_rounded,
                          title: 'No goals set for today',
                          subtitle:
                              'Set daily goals to stay accountable\nand track what matters most.',
                          actionLabel: 'Add first goal',
                          onAction: () => _showAddGoalSheet(context, ref),
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.base,
                        ),
                        itemCount: goals.length,
                        itemBuilder: (context, index) {
                          final goal = goals[index];

                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: ColorCard(
                              color: goal.completed
                                  ? AppColors.cardGreen
                                  : AppColors.cardPeach,
                              child: ListTile(
                                onTap: () async {
                                  await GoalsRepository().toggleGoal(goal.id);

                                  // FIX ISSUE 2: Guard before invalidating
                                  if (!context.mounted) return;
                                  ref.invalidate(goalsProvider);
                                },
                                onLongPress: () async {
                                  final shouldDelete = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogContext) {
                                      return Dialog(
                                        backgroundColor: AppColors.bgCard,
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                              AppRadius.xl),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(
                                              AppSpacing.xl),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              // Floating soft icon
                                              Container(
                                                width: 64,
                                                height: 64,
                                                decoration: BoxDecoration(
                                                  color: AppColors.danger
                                                      .withOpacity(0.1),
                                                  shape: BoxShape.circle,
                                                ),
                                                child: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  color: AppColors.danger,
                                                  size: 32,
                                                ),
                                              ),
                                              const SizedBox(
                                                  height: AppSpacing.lg),

                                              // Typography
                                              Text(
                                                'Drop this goal?',
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.textPrimary,
                                                ),
                                              ),
                                              const SizedBox(
                                                  height: AppSpacing.sm),
                                              Text(
                                                'Are you sure you want to delete\n"${goal.title}"?',
                                                textAlign: TextAlign.center,
                                                style: GoogleFonts.dmSans(
                                                  fontSize: 14,
                                                  color:
                                                      AppColors.textSecondary,
                                                  height: 1.4,
                                                ),
                                              ),
                                              const SizedBox(
                                                  height: AppSpacing.xl),

                                              // Pill Buttons
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: TextButton(
                                                      style:
                                                          TextButton.styleFrom(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                vertical: 14),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      AppRadius
                                                                          .full),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              dialogContext,
                                                              false),
                                                      child: Text(
                                                        'Keep it',
                                                        style:
                                                            GoogleFonts.dmSans(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: AppColors
                                                              .textSecondary,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(
                                                      width: AppSpacing.md),
                                                  Expanded(
                                                    child: ElevatedButton(
                                                      style: ElevatedButton
                                                          .styleFrom(
                                                        backgroundColor:
                                                            AppColors.danger,
                                                        foregroundColor:
                                                            Colors.white,
                                                        elevation: 0,
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                                vertical: 14),
                                                        shape:
                                                            RoundedRectangleBorder(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      AppRadius
                                                                          .full),
                                                        ),
                                                      ),
                                                      onPressed: () =>
                                                          Navigator.pop(
                                                              dialogContext,
                                                              true),
                                                      child: Text(
                                                        'Delete',
                                                        style:
                                                            GoogleFonts.dmSans(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  );

                                  if (shouldDelete == true) {
                                    await GoalsRepository().deleteGoal(goal.id);

                                    // FIX ISSUE 2: Guard before invalidating
                                    if (!context.mounted) return;
                                    ref.invalidate(goalsProvider);
                                  }
                                },
                                leading: Icon(
                                  goal.completed
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: goal.completed
                                      ? AppColors.success
                                      : AppColors.textPrimary,
                                ),
                                title: Text(
                                  goal.title,
                                  style: TextStyle(
                                    decoration: goal.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalSummaryBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsProvider);

    return goalsAsync.when(
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (goals) {
        final totalGoals = goals.length;
        final completedGoals = goals.where((goal) => goal.completed).length;
        final progress = totalGoals == 0 ? 0.0 : completedGoals / totalGoals;
        final percentage = (progress * 100).round();

        return ColorCard(
          color: AppColors.cardGreen,
          padding: const EdgeInsets.all(
            AppSpacing.base,
          ),
          child: Row(
            children: [
              _SummaryItem(
                value: '$totalGoals',
                label: 'Set',
                color: AppColors.textPrimary,
              ),
              _buildDivider(),
              _SummaryItem(
                value: '$completedGoals',
                label: 'Done',
                color: AppColors.success,
              ),
              _buildDivider(),
              _SummaryItem(
                value: '$percentage%',
                label: 'Complete',
                color: AppColors.accentPrimary,
              ),
              const Spacer(),
              ProgressRing(
                progress: progress,
                size: 48,
                strokeWidth: 4,
                progressColor: AppColors.accentPrimary,
                trackColor: Colors.white.withOpacity(0.5),
                child: Text(
                  '$percentage%',
                  style: GoogleFonts.dmSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDivider() {
    return Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
      ),
      color: Colors.white.withOpacity(0.5),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final String value;
  final String label;
  final Color color;

  const _SummaryItem(
      {required this.value, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: GoogleFonts.dmSans(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 10,
            color: AppColors.textSecondary,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}
