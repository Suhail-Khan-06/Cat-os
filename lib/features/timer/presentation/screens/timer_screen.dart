import 'dart:async';
import 'dart:math' as math;
import 'package:cat_os/core/services/brutal_coach_service.dart';
import 'package:cat_os/features/dashboard/providers/dashboard_provider.dart';
import 'package:cat_os/features/timer/providers/session_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../data/repositories/session_repository.dart';
import '../../providers/timer_provider.dart';
import 'session_history_screen.dart';

// ─── Providers ────────────────────────────────────────────────────────────────
final sessionGoalProvider = StateProvider<int>((ref) => 45 * 60);

// Wrap repository in a provider for clean, testable access
final sessionRepositoryProvider = Provider((ref) => SessionRepository());

// ─── Main Screen ──────────────────────────────────────────────────────────────
class TimerScreen extends ConsumerWidget {
  const TimerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            children: [
              // ─── Header ───────────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.base, AppSpacing.lg, AppSpacing.base, 0),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Study Timer',
                          style: GoogleFonts.dmSans(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Focus & track your sessions',
                          style: GoogleFonts.dmSans(
                            fontSize: 12,
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SessionHistoryScreen(),
                          ),
                        );
                      },
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.bgCard,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.history_rounded,
                              size: 15,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Text(
                              'History',
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: AppSpacing.huge),

              // ─── Timer Display ────────────────────────────────────────────
              const _TimerDisplay(),

              const SizedBox(height: AppSpacing.xl),

              // ─── Configurations ───────────────────────────────────────────
              const _SubjectSelector(),
              const SizedBox(height: AppSpacing.md),
              const _GoalSelector(),

              const SizedBox(height: AppSpacing.xxl),

              // ─── Controls ─────────────────────────────────────────────────
              _TimerControls(
                onStart: () {
                  ref.read(timerProvider.notifier).start(
                        ref.read(sessionGoalProvider),
                      );
                  // Arch 3: Cancel punishing constraints instantly whenever user acts
                  unawaited(BrutalCoachService().cancelAll());
                },
                onPause: () => ref.read(timerProvider.notifier).pause(),
                onResume: () => ref.read(timerProvider.notifier).resume(),
                onStop: () => ref.read(timerProvider.notifier).stop(),
              ),

              const SizedBox(height: AppSpacing.massive),

              // ─── Daily Statistics ─────────────────────────────────────────
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _DailyProgressBar(),
              ),
              const SizedBox(height: AppSpacing.base),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _TodayStatsCard(),
              ),
              const SizedBox(height: AppSpacing.xxl),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Session Goal Selector ────────────────────────────────────────────────────
class _GoalSelector extends ConsumerWidget {
  const _GoalSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentGoal = ref.watch(sessionGoalProvider);
    final timerState = ref.watch(timerProvider);
    final isLocked = timerState.isRunning || timerState.isPaused;

    final goals = [25, 45, 60, 90]; // Minutes

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            children: goals.map((mins) {
              final seconds = mins * 60;
              return AppChip(
                label: '${mins}m',
                isSelected: currentGoal == seconds,
                selectedColor: AppColors.accentPrimary,
                onTap: () {
                  if (isLocked) return;
                  ref.read(sessionGoalProvider.notifier).state = seconds;
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

// ─── Timer Display & Ring ─────────────────────────────────────────────────────
class _TimerDisplay extends ConsumerWidget {
  const _TimerDisplay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);
    final targetSeconds = ref.watch(sessionGoalProvider);

    final isCompleted = timerState.elapsedSeconds >= targetSeconds;
    final progress =
        (timerState.elapsedSeconds / targetSeconds).clamp(0.0, 1.0);

    final status = timerState.isRunning
        ? (isCompleted ? 'Goal Reached! Extra focus 🔥' : 'Studying...')
        : timerState.isPaused
            ? 'Paused'
            : 'Ready to study';

    final hours =
        (timerState.elapsedSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes =
        ((timerState.elapsedSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (timerState.elapsedSeconds % 60).toString().padLeft(2, '0');

    return SizedBox(
      width: 270,
      height: 270,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 🧘‍♂️ The Breathing Focus Halo
          _BreathingBackground(isRunning: timerState.isRunning),

          // Smoothly animated progress ring
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: progress),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            builder: (context, animatedProgress, child) {
              return CustomPaint(
                size: const Size(230, 230),
                painter: _TimerRingPainter(
                  progress: animatedProgress,
                  isCompleted: isCompleted,
                ),
              );
            },
          ),

          // Time & Status Text
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$hours:$minutes:$seconds',
                style: GoogleFonts.jetBrainsMono(
                  fontSize: 38,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                  letterSpacing: -2,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 300),
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  fontWeight: isCompleted ? FontWeight.w600 : FontWeight.w400,
                  color: isCompleted
                      ? const Color(0xFF15803D)
                      : AppColors.textSecondary,
                ),
                child: Text(status),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimerRingPainter extends CustomPainter {
  final double progress;
  final bool isCompleted;

  const _TimerRingPainter({
    required this.progress,
    required this.isCompleted,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 100.0;
    const strokeWidth = 10.0;

    // Track — always visible, subtle tinted fill
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFFF1F0F9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0.003) {
      final arcColor =
          isCompleted ? const Color(0xFF15803D) : const Color(0xFF5B21B6);

      final endAngle = -math.pi / 2 + (math.pi * 2 * progress.clamp(0.0, 1.0));

      // Progress arc
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..color = arcColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round,
      );

      // Endpoint dot
      canvas.drawCircle(
        Offset(
          center.dx + radius * math.cos(endAngle),
          center.dy + radius * math.sin(endAngle),
        ),
        strokeWidth / 2 - 1,
        Paint()..color = arcColor,
      );
    }

    // Minute tick marks — outside the ring only
    final tickPaint = Paint()
      ..color = const Color(0x1F000000)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < 60; i++) {
      if (i % 5 != 0) continue;
      final angle = (i / 60) * math.pi * 2 - math.pi / 2;
      const innerR = radius + strokeWidth / 2 + 6;
      const outerR = innerR + 5.0;
      canvas.drawLine(
        Offset(center.dx + innerR * math.cos(angle),
            center.dy + innerR * math.sin(angle)),
        Offset(center.dx + outerR * math.cos(angle),
            center.dy + outerR * math.sin(angle)),
        tickPaint,
      );
    }
  }

  @override
  bool shouldRepaint(_TimerRingPainter old) {
    return old.progress != progress || old.isCompleted != isCompleted;
  }
}

class _SubjectSelector extends ConsumerWidget {
  const _SubjectSelector();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);
    final selected = timerState.selectedSubject;
    final isLocked = timerState.isRunning || timerState.isPaused;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: CatSubject.values.map((s) {
          return AppChip(
            label: s.shortName,
            isSelected: selected == s,
            selectedColor: s.color,
            onTap: () {
              if (isLocked) return;
              ref.read(timerProvider.notifier).selectSubject(s);
            },
          );
        }).toList(),
      ),
    );
  }
}

class _TimerControls extends ConsumerWidget {
  final VoidCallback onStart;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onStop;

  const _TimerControls({
    required this.onStart,
    required this.onPause,
    required this.onResume,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);

    // Idle
    if (!timerState.isRunning && !timerState.isPaused) {
      return _PrimaryTimerButton(
        icon: Icons.play_arrow_rounded,
        onTap: onStart,
      );
    }

    // Running or Paused
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _SecondaryTimerButton(
          icon: Icons.stop_rounded,
          onTap: () => _showStopSheet(context, ref),
        ),
        const SizedBox(width: AppSpacing.lg),
        _PrimaryTimerButton(
          icon: timerState.isRunning
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          onTap: timerState.isRunning ? onPause : onResume,
        ),
      ],
    );
  }

  void _showStopSheet(BuildContext context, WidgetRef ref) {
    final timerState = ref.read(timerProvider);

    if (timerState.isRunning) {
      ref.read(timerProvider.notifier).pause();
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => const _StopSheetContent(),
    ).then((_) {
      // FIX ISSUE 16: If user swipes the sheet away, resume the timer
      if (ref.read(timerProvider).isPaused) {
        ref.read(timerProvider.notifier).resume();
      }
    });
  }
}

// ─── Stop Sheet UI (Live Watcher) ─────────────────────────────────────────────
class _StopSheetContent extends ConsumerWidget {
  const _StopSheetContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);

    final hours =
        (timerState.elapsedSeconds ~/ 3600).toString().padLeft(2, '0');
    final minutes =
        ((timerState.elapsedSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final seconds = (timerState.elapsedSeconds % 60).toString().padLeft(2, '0');

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'End Study Session?',
            style: GoogleFonts.dmSans(
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          Text(
            '$hours:$minutes:$seconds',
            style: GoogleFonts.jetBrainsMono(
              fontSize: 28,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: timerState.elapsedSeconds < 10
                  ? null
                  : () async {
                      if (timerState.startedAt == null) {
                        if (context.mounted) Navigator.pop(context);
                        return;
                      }

                      await ref.read(sessionRepositoryProvider).saveSession(
                            subject: timerState.selectedSubject.shortName,
                            durationSeconds: timerState.elapsedSeconds,
                            startedAt: timerState.startedAt!,
                            endedAt: DateTime.now(),
                          );

                      // FIX ISSUE 1: Critical mount guard before Riverpod reads
                      if (!context.mounted) return;

                      ref.invalidate(allSessionsProvider);
                      ref.invalidate(todaySessionsProvider);
                      ref.invalidate(todayStudySecondsProvider);
                      ref.invalidate(todaySessionCountProvider);
                      ref.invalidate(totalStudyHoursProvider);
                      ref.invalidate(streakProvider);

                      ref.read(timerProvider.notifier).stop();

                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Session saved')),
                      );
                    },
              child: Text(
                timerState.elapsedSeconds < 10 ? 'Too Short' : 'Save Session',
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () {
                if (timerState.elapsedSeconds > 300) {
                  _showDiscardConfirmation(context, ref);
                } else {
                  Navigator.pop(context);
                  ref.read(timerProvider.notifier).stop();
                }
              },
              child: const Text('Discard Session'),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () {
                Navigator.pop(context);
                if (timerState.isPaused) {
                  ref.read(timerProvider.notifier).resume();
                }
              },
              child: const Text('Continue Studying'),
            ),
          ),
        ],
      ),
    );
  }

  void _showDiscardConfirmation(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          'Discard Session?',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
        content: Text(
          'You have studied for over 5 minutes. Are you sure you want to discard this session? It will not be added to your history.',
          style: GoogleFonts.dmSans(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
              ref.read(timerProvider.notifier).stop();
            },
            child: const Text(
              'Discard',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Button Widgets ───────────────────────────────────────────────────────────
class _PrimaryTimerButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _PrimaryTimerButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Toggle Timer',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.accentPrimary,
            boxShadow: [
              BoxShadow(
                color: AppColors.accentPrimary.withOpacity(0.25),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 34),
        ),
      ),
    );
  }
}

class _SecondaryTimerButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _SecondaryTimerButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Stop Timer',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.bgCard,
            border: Border.all(color: AppColors.borderDefault),
          ),
          child: Icon(icon, color: AppColors.textPrimary, size: 24),
        ),
      ),
    );
  }
}

// ─── Daily Progress Elements ──────────────────────────────────────────────────
class _DailyProgressBar extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // NOTE: todayStudySecondsProvider must only reflect SAVED sessions.
    // Live session seconds are added separately via timerProvider.
    // Do NOT invalidate todayStudySecondsProvider mid-session.
    final savedSeconds = ref.watch(todayStudySecondsProvider).valueOrNull ?? 0;
    final liveSeconds = ref.watch(timerProvider).elapsedSeconds;
    final elapsedSeconds = savedSeconds + liveSeconds;

    const target = AppConstants.defaultDailyTargetSeconds;
    final progress = (elapsedSeconds / target).clamp(0.0, 1.0);

    final hours = elapsedSeconds ~/ 3600;
    final minutes = (elapsedSeconds % 3600) ~/ 60;
    final label = hours > 0 ? '${hours}h ${minutes}m / 3h' : '${minutes}m / 3h';

    return AppCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.base,
        vertical: AppSpacing.md,
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.cardGreen,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: const Icon(
              Icons.schedule_rounded,
              size: 16,
              color: AppColors.success,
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
                      'Daily target',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      label,
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.full),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: AppColors.borderSubtle,
                    valueColor: const AlwaysStoppedAnimation(
                      AppColors.accentPrimary,
                    ),
                    minHeight: 5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodayStatsCard extends ConsumerWidget {
  const _TodayStatsCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timerState = ref.watch(timerProvider);
    final studyAsync = ref.watch(todayStudySecondsProvider);
    final sessionAsync = ref.watch(todaySessionCountProvider);
    final streakAsync = ref.watch(streakProvider);

    // Show loading state without nesting when() calls
    if (studyAsync.isLoading ||
        sessionAsync.isLoading ||
        streakAsync.isLoading) {
      return const AppCard(
        child: SizedBox(
          height: 80,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    final seconds = studyAsync.valueOrNull ?? 0;
    final sessions = sessionAsync.valueOrNull ?? 0;
    final streak = streakAsync.valueOrNull ?? 0;

    final totalSeconds = seconds +
        ((timerState.isRunning || timerState.isPaused)
            ? timerState.elapsedSeconds
            : 0);

    return AppCard(
      child: IntrinsicHeight(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            Expanded(
              child: _StatItem(
                icon: Icons.schedule,
                label: 'Today',
                value: _formatDuration(totalSeconds),
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.borderSubtle,
            ),
            Expanded(
              child: _StatItem(
                icon: Icons.timer,
                label: 'Sessions',
                value: '$sessions',
              ),
            ),
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: AppColors.borderSubtle,
            ),
            Expanded(
              child: _StatItem(
                icon: Icons.local_fire_department,
                label: 'Streak',
                value: '$streak d',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }
}

class _StatItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _StatItem({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 20, color: AppColors.accentPrimary),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.dmSans(
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.dmSans(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _BreathingBackground extends StatefulWidget {
  final bool isRunning;
  const _BreathingBackground({required this.isRunning});

  @override
  State<_BreathingBackground> createState() => _BreathingBackgroundState();
}

class _BreathingBackgroundState extends State<_BreathingBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;

  @override
  void initState() {
    super.initState();
    // 4 seconds = a deep, calming breath cycle
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.08).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );

    _opacityAnimation = Tween<double>(begin: 0.35, end: 0.15).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutSine),
    );

    if (widget.isRunning) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(_BreathingBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRunning && !oldWidget.isRunning) {
      _controller.repeat(reverse: true);
    } else if (!widget.isRunning && oldWidget.isRunning) {
      // Smoothly exhale back to rest state when paused/stopped
      _controller.animateTo(
        0.0,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.cardPurple.withOpacity(_opacityAnimation.value),
            ),
          ),
        );
      },
    );
  }
}
