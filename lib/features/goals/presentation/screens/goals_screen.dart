import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../providers/goals_provider.dart';
import '../../data/repositories/goals_repository.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import 'goal_history_screen.dart';

// GoalsScreen is a ConsumerStatefulWidget so `ref` is always the live,
// widget-bound ref — never a stale build-scoped snapshot.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({super.key});

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  Future<void> _showAddGoalSheet() async {
    // Pass the notifier reference — NOT the ref itself — into the sheet widget.
    // The sheet is a separate widget subtree; passing `ref` directly is unsafe
    // because the sheet outlives a single build call.
    final notifier = ref.read(goalsProvider.notifier);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // _AddGoalSheet is a proper StatefulWidget with its own dispose().
      // The TextEditingController lives inside that State and is disposed
      // in State.dispose() — which Flutter calls AFTER the close animation
      // fully completes, never mid-animation.
      builder: (_) => _AddGoalSheet(notifier: notifier),
    );
  }

  Future<void> _showRecurringManageSheet(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(goalsRepositoryProvider);

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return FutureBuilder<List<String>>(
          future: repo.getRecurringTitles(),
          builder: (context, snapshot) {
            final titles = snapshot.data ?? [];

            return StatefulBuilder(
              builder: (sheetContext, setSheetState) {
                return SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recurring goals',
                          style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Stops a goal from reappearing tomorrow. Every day '
                          'it already logged stays in your history untouched.',
                          style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: AppSpacing.base),
                        if (!snapshot.hasData)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (titles.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                            child: Text(
                              'No recurring goals right now.',
                              style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textTertiary),
                            ),
                          )
                        else
                          ...titles.map((title) {
                            return Padding(
                              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      title,
                                      style: GoogleFonts.dmSans(fontSize: 14),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () async {
                                      await repo.removeRecurringTitle(title);
                                      setSheetState(() => titles.remove(title));
                                    },
                                    child: Text(
                                      'Stop repeating',
                                      style: GoogleFonts.dmSans(color: AppColors.danger, fontSize: 12),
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
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: Column(
          children: [
            // ── Header ──────────────────────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.base,
                  AppSpacing.lg, AppSpacing.base, AppSpacing.base),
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
                    onTap: () => _showRecurringManageSheet(context, ref),
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(right: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.borderDefault),
                      ),
                      child:  Icon(
                        Icons.repeat_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const GoalHistoryScreen()),
                      );
                    },
                    child: Container(
                      width: 40,
                      height: 40,
                      margin: const EdgeInsets.only(right: AppSpacing.sm),
                      decoration: BoxDecoration(
                        color: AppColors.bgCard,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.borderDefault),
                      ),
                      child:  Icon(
                        Icons.history_rounded,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: _showAddGoalSheet,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.accentPrimary,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accentPrimary.withValues(alpha: 0.30),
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

            // ── Weekly strip ─────────────────────────────────────────────────
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
              child: _WeeklyGoalsStrip(),
            ),

            const SizedBox(height: AppSpacing.base),

            // ── Summary bar ──────────────────────────────────────────────────
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: AppSpacing.base),
              child: const _GoalSummaryBar(),
            ),

            const SizedBox(height: AppSpacing.xl),

            // ── Goal list ────────────────────────────────────────────────────
            Expanded(
              child: _GoalList(onAddGoal: _showAddGoalSheet),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Goal List ────────────────────────────────────────────────────────────────
// Extracted into its own ConsumerWidget so it rebuilds independently of the
// header/strip, and so `ref` here is always scoped correctly to this widget.
// New: goals split into "To do" and "Completed" sections instead of one
// flat list -- what's still outstanding today should be the thing you see
// first, with what's already done tucked below (and collapsible, so a long
// completed list doesn't push the actual to-dos off-screen).

class _GoalList extends ConsumerStatefulWidget {
  final VoidCallback onAddGoal;
  const _GoalList({required this.onAddGoal});

  @override
  ConsumerState<_GoalList> createState() => _GoalListState();
}

class _GoalListState extends ConsumerState<_GoalList> {
  bool _completedExpanded = true;

  @override
  Widget build(BuildContext context) {
    // FIX: use skipLoadingOnRefresh so that after an optimistic update the
    // list never flashes back to a loading spinner — it keeps showing the
    // current data while the DB re-sync happens in the background.
    final goalsAsync = ref.watch(goalsProvider);

    return goalsAsync.when(
      skipLoadingOnRefresh: true,   // ← key: no spinner flash on re-fetch
      skipLoadingOnReload: false,
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (error, stack) => Center(
        child: Text(error.toString(), textAlign: TextAlign.center),
      ),
      data: (goals) {
        if (goals.isEmpty) {
          return EmptyStateWidget(
            icon: Icons.check_circle_outline_rounded,
            title: 'No goals set for today',
            subtitle:
                'Set daily goals to stay accountable\nand track what matters most.',
            actionLabel: 'Add first goal',
            onAction: widget.onAddGoal,
          );
        }

        final incomplete = goals.where((g) => !g.completed).toList();
        final completed = goals.where((g) => g.completed).toList();

        return ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          children: [
            if (incomplete.isNotEmpty) ...[
              _GoalSectionHeader(label: 'To do', count: incomplete.length),
              const SizedBox(height: AppSpacing.sm),
              for (final goal in incomplete)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: _GoalTile(goal: goal),
                ),
            ] else if (completed.isNotEmpty) ...[
              // Everything's done but nothing to hide it behind -- a small
              // celebratory moment instead of just an empty "to do" gap.
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
                child: Row(
                  children: [
                    Icon(Icons.celebration_rounded,
                        size: 18, color: AppColors.success),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      'All done for today',
                      style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (completed.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.base),
              GestureDetector(
                onTap: () => setState(() => _completedExpanded = !_completedExpanded),
                child: Row(
                  children: [
                    Expanded(
                      child: _GoalSectionHeader(
                        label: 'Completed',
                        count: completed.length,
                      ),
                    ),
                    Icon(
                      _completedExpanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: AppColors.textTertiary,
                    ),
                  ],
                ),
              ),
              if (_completedExpanded) ...[
                const SizedBox(height: AppSpacing.sm),
                for (final goal in completed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _GoalTile(goal: goal),
                  ),
              ],
            ],
            const SizedBox(height: AppSpacing.xl),
          ],
        );
      },
    );
  }
}

class _GoalSectionHeader extends StatelessWidget {
  final String label;
  final int count;
  const _GoalSectionHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label · $count',
      style: GoogleFonts.dmSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: AppColors.textSecondary,
      ),
    );
  }
}

// ─── Goal Tile ────────────────────────────────────────────────────────────────
// Each tile is its own widget so long-press delete dialog captures a ref
// that is scoped to this tile and is always valid.

class _GoalTile extends ConsumerWidget {
  final dynamic goal; // DailyGoal
  const _GoalTile({required this.goal});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ColorCard(
      color: goal.completed ? AppColors.cardGreen : AppColors.cardPeach,
      child: ListTile(
        onTap: () {
          // Call without await — the optimistic update in GoalsNotifier
          // makes the toggle appear instantly; no need to block the tap.
          ref.read(goalsProvider.notifier).toggleGoal(goal.id);
        },
        // Deliberately no onLongPress/delete here any more: once a goal is
        // logged for a day, that record is permanent -- whether you
        // completed it or not. Toggling complete/incomplete is the only
        // mutation a goal instance gets. See Goal History for the full,
        // permanent record, and "Manage recurring" (goals screen header)
        // to stop a recurring goal from reappearing tomorrow without
        // touching any already-logged day.
        leading: Icon(
          goal.completed
              ? Icons.check_circle
              : Icons.radio_button_unchecked,
          color:
              goal.completed ? AppColors.success : AppColors.textPrimary,
        ),
        title: Text(
          goal.title,
          style: TextStyle(
            decoration:
                goal.completed ? TextDecoration.lineThrough : null,
          ),
        ),
      ),
    );
  }
}

// ─── Weekly Goals Strip ───────────────────────────────────────────────────────

class _WeeklyGoalsStrip extends ConsumerWidget {
  const _WeeklyGoalsStrip();

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weeklyAsync = ref.watch(weeklyGoalsProvider);

    return weeklyAsync.when(
      loading: () => const SizedBox(height: 64),
      error: (_, __) => const SizedBox.shrink(),
      data: (days) {
        final today = DateTime.now();

        return AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base,
            vertical: AppSpacing.md,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days.map((entry) {
              final day = entry.key;
              final (completed, total) = entry.value;
              final isToday = day.year == today.year &&
                  day.month == today.month &&
                  day.day == today.day;
              final progress = total == 0 ? 0.0 : completed / total;
              final hasGoals = total > 0;

              return Column(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: !hasGoals
                          ? AppColors.surfaceSubtle
                          : progress >= 1.0
                              ? AppColors.success
                              : AppColors.success
                                  .withValues(alpha: 0.25 + progress * 0.5),
                      border: isToday
                          ? Border.all(
                              color: AppColors.accentPrimary, width: 2)
                          : null,
                    ),
                    child: hasGoals && progress >= 1.0
                        ? const Icon(Icons.check,
                            size: 15, color: Colors.white)
                        : null,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _dayLabels[day.weekday - 1],
                    style: GoogleFonts.dmSans(
                      fontSize: 10,
                      fontWeight:
                          isToday ? FontWeight.w700 : FontWeight.w500,
                      color: isToday
                          ? AppColors.accentPrimary
                          : AppColors.textTertiary,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

// ─── Goal Summary Bar ─────────────────────────────────────────────────────────

class _GoalSummaryBar extends ConsumerWidget {
  const _GoalSummaryBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(goalsProvider);

    return goalsAsync.when(
      skipLoadingOnRefresh: true,
      loading: () => const SizedBox.shrink(),
      error: (_, __) => const SizedBox.shrink(),
      data: (goals) {
        final totalGoals = goals.length;
        final completedGoals =
            goals.where((goal) => goal.completed).length;
        final progress =
            totalGoals == 0 ? 0.0 : completedGoals / totalGoals;
        final percentage = (progress * 100).round();

        return ColorCard(
          color: AppColors.cardGreen,
          padding: const EdgeInsets.all(AppSpacing.base),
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
                trackColor: Colors.white.withValues(alpha: 0.5),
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

  Widget _buildDivider() => Container(
        width: 1,
        height: 28,
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
        color: Colors.white.withValues(alpha: 0.5),
      );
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

// ─── Add Goal Sheet ───────────────────────────────────────────────────────────
//
// WHY a proper StatefulWidget instead of StatefulBuilder + an external controller:
//
// StatefulBuilder has no dispose() callback. When we called
// `controller.dispose()` right after `showModalBottomSheet` returned, Flutter
// had already started the sheet's close animation — the TextField was still
// in the tree for one more frame and tried to attach a listener to the now-
// disposed controller → crash.
//
// A StatefulWidget's State.dispose() is called by Flutter only AFTER the
// widget is fully removed from the tree (post-animation). The controller
// therefore lives exactly as long as the sheet's animation, never shorter.

class _AddGoalSheet extends StatefulWidget {
  final GoalsNotifier notifier;
  const _AddGoalSheet({required this.notifier});

  @override
  State<_AddGoalSheet> createState() => _AddGoalSheetState();
}

class _AddGoalSheetState extends State<_AddGoalSheet> {
  late final TextEditingController _controller;
  bool _repeatDaily = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    // Flutter calls this AFTER the close animation finishes — safe to dispose.
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final title = _controller.text.trim();
    if (title.isEmpty) return;

    // Capture repeatDaily value now, before anything async.
    final recurring = _repeatDaily;

    // Close the sheet first — feels instant to the user.
    if (mounted) Navigator.pop(context);

    // The notifier does an optimistic update, so the goal appears in the
    // list immediately even though the DB write is async.
    await widget.notifier.addGoal(title, recurring: recurring);
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 20,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Add Goal',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _controller,
              autofocus: true,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Enter goal',
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _repeatDaily,
              onChanged: (value) =>
                  setState(() => _repeatDaily = value ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Repeat daily',
                style: GoogleFonts.dmSans(fontWeight: FontWeight.w500),
              ),
              subtitle: const Text('Reappears fresh every morning'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _submit,
                child: const Text('Save Goal'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
