import 'dart:async';
import 'dart:math' as math;
import 'package:cat_os/core/services/brutal_coach_service.dart';
import 'package:cat_os/core/services/app_settings_provider.dart';
import 'package:cat_os/core/services/session_notes_service.dart';
import 'package:cat_os/core/services/shared_notifications_plugin.dart';
import 'package:cat_os/features/dashboard/providers/dashboard_provider.dart';
import 'package:cat_os/features/timer/providers/session_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../providers/timer_provider.dart';
import '../../providers/stop_sheet_request_provider.dart';
import 'session_history_screen.dart';

// ─── Providers ────────────────────────────────────────────────────────────────
final sessionGoalProvider = StateProvider<int>((ref) => 45 * 60);

// sessionRepositoryProvider now lives in session_provider.dart

// ─── Main Screen ──────────────────────────────────────────────────────────────
class TimerScreen extends ConsumerStatefulWidget {
  const TimerScreen({super.key});

  @override
  ConsumerState<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends ConsumerState<TimerScreen> {
  // Bug fix: the shell only keeps the *current* tab's screen mounted (it's
  // not an IndexedStack -- switching tabs fully disposes the old one), so
  // TimerScreen doesn't exist at all while a different tab is showing. The
  // previous approach (ref.listenManual registered in initState) only
  // reacts to *future* changes to stopSheetRequestProvider -- if the
  // notification's End action set the flag while this screen wasn't
  // mounted, a freshly-created listener registered later would never see
  // that as a "change" (the flag was already true before it started
  // listening) and the request would be silently lost. Checking the
  // CURRENT value via ref.watch() in build() instead means the very first
  // build after this screen (re)mounts catches an already-true flag, not
  // just a transition that happens to occur while already watching.
  void _handleStopSheetRequest(bool requested) {
    if (!requested) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Reset immediately so it can't reopen the sheet again on some
      // unrelated later rebuild.
      ref.read(stopSheetRequestProvider.notifier).state = false;
      _openStopSheet();
    });
  }

  void _openStopSheet() {
    if (!mounted) return;
    final timerState = ref.read(timerProvider);
    if (!timerState.isRunning && !timerState.isPaused) return;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (_) => const _StopSheetContent(),
    ).then((_) {
      if (ref.read(timerProvider).isPaused) {
        ref.read(timerProvider.notifier).resume();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Must be a plain ref.watch call directly in build (not buried inside
    // a callback) so Riverpod registers it as a dependency and rebuilds
    // this widget whenever the flag changes, on top of catching an
    // already-true value the moment this screen (re)mounts.
    _handleStopSheetRequest(ref.watch(stopSheetRequestProvider));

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
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 8,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                             Icon(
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
              // Subject picker sits above Start (2.1): every session starts
              // with a deliberate choice instead of a silent default.
              const _SubjectSelector(),
              const SizedBox(height: AppSpacing.md),
              const _GoalSelector(),

              const SizedBox(height: AppSpacing.xxl),

              // ─── Controls ─────────────────────────────────────────────────
              _TimerControls(
                onStart: () {
                  // Clear pending coach nags FIRST, then start the timer.
                  // The old order started the timer (which posts the ongoing
                  // notification) and then fired an unawaited cancelAll(),
                  // which raced it and could delete the notification it had
                  // just posted. cancelAllExceptActiveTimer() can't do that,
                  // but doing it first removes the race entirely.
                  unawaited(cancelAllExceptActiveTimer());
                  ref.read(timerProvider.notifier).start(
                        ref.read(sessionGoalProvider),
                      );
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

    // Engagement fix 2.1: the ring (and breathing halo) take on the chosen
    // subject's color while running, so the timer visually reflects what
    // you're actually studying instead of always looking the same.
    final subjectColor =
        timerState.selectedSubject?.color ?? AppColors.accentSecondary;

    final status = timerState.isRunning
        ? (isCompleted ? 'Goal Reached! Extra focus 🔥' : 'Studying...')
        : timerState.isPaused
            ? 'Paused'
            : (timerState.selectedSubject == null
                ? 'Pick a subject to begin'
                : 'Ready to study');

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
          _BreathingBackground(
            isRunning: timerState.isRunning,
            color: subjectColor,
          ),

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
                  subjectColor: subjectColor,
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
                      ? AppColors.success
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
  final Color subjectColor;

  const _TimerRingPainter({
    required this.progress,
    required this.isCompleted,
    required this.subjectColor,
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
        ..color = AppColors.borderDefault
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (progress > 0.003) {
      final arcColor = isCompleted ? AppColors.success : subjectColor;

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
      ..color = AppColors.textTertiary.withValues(alpha: 0.35)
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
    return old.progress != progress ||
        old.isCompleted != isCompleted ||
        old.subjectColor != subjectColor;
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
      child: Column(
        children: [
          Wrap(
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
          if (selected == null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Choose a subject to unlock Start',
              style: GoogleFonts.dmSans(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ],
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
      // Engagement fix 2.1: Start stays disabled until a subject is chosen.
      // BUG FIX: previously onTap was just `null` when disabled, so tapping
      // the button did nothing with zero feedback -- looked like the app
      // was broken. Now it always responds: either starts the timer, or
      // tells you why it can't.
      final canStart = timerState.selectedSubject != null;
      return _PrimaryTimerButton(
        icon: Icons.play_arrow_rounded,
        onTap: canStart
            ? onStart
            : () {
                HapticFeedback.selectionClick();
                ScaffoldMessenger.of(context).clearSnackBars();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Pick a subject above to start the timer'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
        isDisabledStyle: !canStart,
        color: timerState.selectedSubject?.color,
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
          color: timerState.selectedSubject?.color,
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
                      if (timerState.startedAt == null ||
                          timerState.selectedSubject == null) {
                        if (context.mounted) Navigator.pop(context);
                        return;
                      }

                      // Snapshot everything the payoff sheet needs BEFORE we
                      // stop the timer (stop() resets state to initial).
                      final subject = timerState.selectedSubject!;
                      final sessionSeconds = timerState.elapsedSeconds;
                      final targetSeconds =
                          ref.read(appSettingsProvider).dailyTargetSeconds;

                      final sessionId =
                          await ref.read(sessionRepositoryProvider).saveSession(
                                subject: subject.shortName,
                                durationSeconds: sessionSeconds,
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

                      // Engagement fix 2.2: pull the freshly-invalidated
                      // numbers so the payoff sheet reflects this session.
                      final todayTotalSeconds =
                          await ref.read(todayStudySecondsProvider.future);
                      final streak = await ref.read(streakProvider.future);
                      final todaySessions =
                          await ref.read(todaySessionsProvider.future);
                      final subjectTodaySeconds = todaySessions
                          .where((s) => s.subject == subject.shortName)
                          .fold<int>(0, (sum, s) => sum + s.durationSeconds);

                      final justHitGoal = todayTotalSeconds >= targetSeconds &&
                          (todayTotalSeconds - sessionSeconds) < targetSeconds;

                      // Engagement fix 2.5: carrot alongside the stick — fire
                      // a positive nudge right after a good session instead
                      // of only ever threatening about missed ones.
                      if (justHitGoal) {
                        unawaited(BrutalCoachService().showPositiveNudge(
                          title: '🎯 Goal hit',
                          body: "Day $streak locked in. Nice work today.",
                        ));
                      } else if (streak > 1) {
                        unawaited(BrutalCoachService().showPositiveNudge(
                          title: '🔥 Streak alive',
                          body: 'Day $streak — keep it going.',
                        ));
                      }

                      ref.read(timerProvider.notifier).stop();

                      // BUG FIX: three more awaits happened above since the
                      // last mount check (fetching streak/today/session
                      // totals). Re-check right before touching context
                      // again, or Navigator.pop/showModalBottomSheet can be
                      // called on a dead context and crash if the screen
                      // was closed mid-fetch.
                      if (!context.mounted) return;

                      Navigator.pop(context);

                      showModalBottomSheet(
                        context: context,
                        backgroundColor: AppColors.bgCard,
                        isScrollControlled: true,
                        shape: const RoundedRectangleBorder(
                          borderRadius: BorderRadius.vertical(
                              top: Radius.circular(AppRadius.xl)),
                        ),
                        builder: (_) => _PostSessionPayoffSheet(
                          sessionId: sessionId,
                          sessionSeconds: sessionSeconds,
                          todayTotalSeconds: todayTotalSeconds,
                          targetSeconds: targetSeconds,
                          streak: streak,
                          subject: subject,
                          subjectTodaySeconds: subjectTodaySeconds,
                          justHitGoal: justHitGoal,
                        ),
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
            child:  Text(
              'Discard',
              style: TextStyle(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Post-Session Payoff Sheet (engagement fix 2.2) ───────────────────────────
// The single highest-leverage fix in the whole report: the moment right
// after effort is the best place to make the app feel alive, instead of
// saving silently and showing a plain snackbar.
class _PostSessionPayoffSheet extends ConsumerStatefulWidget {
  final int sessionId;
  final int sessionSeconds;
  final int todayTotalSeconds;
  final int targetSeconds;
  final int streak;
  final CatSubject subject;
  final int subjectTodaySeconds;
  final bool justHitGoal;

  const _PostSessionPayoffSheet({
    required this.sessionId,
    required this.sessionSeconds,
    required this.todayTotalSeconds,
    required this.targetSeconds,
    required this.streak,
    required this.subject,
    required this.subjectTodaySeconds,
    required this.justHitGoal,
  });

  @override
  ConsumerState<_PostSessionPayoffSheet> createState() =>
      _PostSessionPayoffSheetState();
}

class _PostSessionPayoffSheetState
    extends ConsumerState<_PostSessionPayoffSheet> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  String _fmt(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m';
    return '${seconds}s';
  }

  Future<void> _finish() async {
    final note = _noteController.text;
    if (note.trim().isNotEmpty) {
      await ref
          .read(sessionNotesServiceProvider)
          .setNote(widget.sessionId, note);
      ref.invalidate(sessionNotesProvider);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final sessionSeconds = widget.sessionSeconds;
    final todayTotalSeconds = widget.todayTotalSeconds;
    final targetSeconds = widget.targetSeconds;
    final streak = widget.streak;
    final subject = widget.subject;
    final subjectTodaySeconds = widget.subjectTodaySeconds;
    final justHitGoal = widget.justHitGoal;

    final progressPct =
        (todayTotalSeconds / targetSeconds).clamp(0.0, 1.0);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        // When the keyboard is up, viewInsets.bottom gives the keyboard
        // height. Adding it here pushes the sheet content up so the
        // TextField stays above the keyboard instead of being hidden under it.
        AppSpacing.xxl + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        // Lets the user scroll to the note field when the keyboard is open
        // without the bottom of the sheet being clipped. reverse: false so
        // the header stays at the top and the note field scrolls into view.
        physics: const BouncingScrollPhysics(),
        child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: subject.color.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  justHitGoal
                      ? Icons.emoji_events_rounded
                      : Icons.check_circle_rounded,
                  color: subject.color,
                ),
              ),
              const SizedBox(width: AppSpacing.base),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      justHitGoal ? 'Goal reached! 🎯' : 'Session logged',
                      style: GoogleFonts.dmSans(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'You studied for ${_fmt(sessionSeconds)}',
                      style: GoogleFonts.dmSans(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),

          // Progress toward today's goal
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Today's goal",
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                '${(progressPct * 100).round()}% complete',
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: LinearProgressIndicator(
              value: progressPct,
              minHeight: 8,
              backgroundColor: AppColors.borderSubtle,
              valueColor:  AlwaysStoppedAnimation(AppColors.accentPrimary),
            ),
          ),

          const SizedBox(height: AppSpacing.lg),

          // Streak + subject total row
          Row(
            children: [
              Expanded(
                child: _PayoffStat(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: AppColors.warning,
                  label: streak > 0 ? "Day $streak — don't break it" : 'Start a streak',
                  value: streak > 0 ? '$streak day${streak == 1 ? '' : 's'}' : '—',
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: _PayoffStat(
                  icon: Icons.donut_large_rounded,
                  iconColor: subject.color,
                  label: '${subject.shortName} today',
                  value: _fmt(subjectTodaySeconds),
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.lg),

          // New feature: quick note field right after the session, while
          // it's still fresh ("struggled with LR sets"). Entirely optional.
          TextField(
            controller: _noteController,
            maxLines: 2,
            autofocus: false,
            // When the user taps the note field, the keyboard appears and
            // viewInsets.bottom changes — that triggers a rebuild of this
            // widget (since it reads MediaQuery.of(context).viewInsets.bottom
            // for padding), which pushes the content up automatically.
            onTap: () {
              // Small delay so the keyboard is fully up before we try to
              // ensure the field is visible. Without this, the scroll
              // position is calculated before the keyboard inset is applied
              // and the field can still end up partially hidden.
              Future.delayed(const Duration(milliseconds: 300), () {
                if (mounted) setState(() {});
              });
            },
            style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textPrimary),
            decoration: InputDecoration(
              hintText: 'Add a quick note (optional)',
              hintStyle: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textTertiary),
              filled: true,
              fillColor: AppColors.surfaceSubtle,
              contentPadding: const EdgeInsets.all(AppSpacing.md),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadius.md),
                borderSide: BorderSide.none,
              ),
            ),
          ),

          const SizedBox(height: AppSpacing.xl),

          SizedBox(
            width: double.infinity,
            child: PrimaryButton(
              label: 'Nice',
              onPressed: _finish,
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _PayoffStat extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _PayoffStat({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(height: AppSpacing.sm),
          Text(
            value,
            style: GoogleFonts.dmSans(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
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
      ),
    );
  }
}

// ─── Button Widgets ───────────────────────────────────────────────────────────
class _PrimaryTimerButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  // True when the button should *look* inactive even though onTap is still
  // set (so a tap can explain why, rather than doing nothing). Defaults to
  // the old behavior of inferring disabled style from a null onTap.
  final bool? isDisabledStyle;

  const _PrimaryTimerButton({
    required this.icon,
    required this.onTap,
    this.color,
    this.isDisabledStyle,
  });

  @override
  Widget build(BuildContext context) {
    final isDisabled = isDisabledStyle ?? (onTap == null);
    final buttonColor = isDisabled
        ? AppColors.borderMuted
        : (color ?? AppColors.accentPrimary);

    return Semantics(
      button: true,
      label: isDisabled ? 'Pick a subject to start timer' : 'Toggle Timer',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: buttonColor,
            boxShadow: isDisabled
                ? []
                : [
                    BoxShadow(
                      color: buttonColor.withValues(alpha: 0.25),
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

    // Bug 1.4: daily target is now editable from Settings instead of a
    // hardcoded 3-hour constant.
    final target = ref.watch(appSettingsProvider).dailyTargetSeconds;
    final progress = (elapsedSeconds / target).clamp(0.0, 1.0);
    final targetHours = target ~/ 3600;

    final hours = elapsedSeconds ~/ 3600;
    final minutes = (elapsedSeconds % 3600) ~/ 60;
    final label = hours > 0
        ? '${hours}h ${minutes}m / ${targetHours}h'
        : '${minutes}m / ${targetHours}h';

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
            child:  Icon(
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
                    valueColor:  AlwaysStoppedAnimation(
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
             VerticalDivider(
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
             VerticalDivider(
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
  final Color color;
  const _BreathingBackground({required this.isRunning, required this.color});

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
              color: widget.color.withValues(alpha: _opacityAnimation.value),
            ),
          ),
        );
      },
    );
  }
}
