// ignore_for_file: unused_local_variable

import 'dart:async';
import 'package:cat_os/core/services/brutal_coach_service.dart';
import 'package:cat_os/core/services/app_settings_provider.dart';
import 'package:cat_os/features/analytics/providers/weak_subject_gap_provider.dart';
import 'package:cat_os/features/dashboard/providers/dashboard_provider.dart';
import 'package:cat_os/features/timer/providers/timer_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../dashboard/presentation/screens/dashboard_screen.dart';
import '../../../timer/presentation/screens/timer_screen.dart';
import '../../../goals/presentation/screens/goals_screen.dart';
import '../../../analytics/presentation/screens/analytics_screen.dart';
import '../../../more/presentation/screens/more_screen.dart';
import '../../../more/presentation/screens/notifications_screen.dart';

// ─── Shell Navigation Provider ────────────────────────────────────────────────

final shellIndexProvider = StateProvider<int>((ref) => NavIndex.dashboard);

// ─── Shell Screen ─────────────────────────────────────────────────────────────

class ShellScreen extends ConsumerStatefulWidget {
  const ShellScreen({super.key});

  @override
  ConsumerState<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends ConsumerState<ShellScreen>
    with WidgetsBindingObserver {
  static const _pages = [
    DashboardScreen(),
    TimerScreen(),
    GoalsScreen(),
    AnalyticsScreen(),
    MoreScreen(),
  ];

  static const _backChannel = MethodChannel('cat_os/back');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Receive the back-press signal from MainActivity when Flutter has
    // nothing left to pop (i.e. the app is about to close). We intercept
    // it here so we can show the timer-loss warning before actually exiting.
    _backChannel.setMethodCallHandler((call) async {
      if (call.method == 'onBack') {
        await _handleAppExit();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_initNotifications());
    });
  }

  Future<void> _initNotifications() async {
    try {
      await BrutalCoachService()
          .init(onNotificationResponse: handleTimerNotificationResponse)
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Notifications are a nice-to-have, not a startup requirement -- if
      // permissions are denied or the plugin call fails/times out, the app
      // just runs without the accountability coach rather than breaking.
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _backChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      unawaited(_triggerCoach(forceReschedule: false));
    }
  }

  // ── Back / exit handling ───────────────────────────────────────────────────

  Future<void> _handleAppExit() async {
    if (!mounted) return;

    final timerState = ref.read(timerProvider);
    final isTimerActive = timerState.isRunning || timerState.isPaused;

    if (!isTimerActive) {
      // Nothing at risk — exit straight away.
      SystemNavigator.pop();
      return;
    }

    final shouldExit = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        title: Text(
          'Timer is still running',
          style: GoogleFonts.dmSans(
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
            fontSize: 16,
          ),
        ),
        content: Text(
          'You have ${_formatElapsed(timerState.elapsedSeconds)} on the clock. '
          'Exiting without saving will lose this session.',
          style: GoogleFonts.dmSans(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Stay',
              style: GoogleFonts.dmSans(
                color: AppColors.accentPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Exit anyway',
              style: GoogleFonts.dmSans(
                color: AppColors.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );

    if (shouldExit == true && mounted) {
      SystemNavigator.pop();
    }
  }

  String _formatElapsed(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = seconds % 60;
    if (h > 0) return '${h}h ${m}m';
    if (m > 0) return '${m}m ${s}s';
    return '${s}s';
  }

  // ── Coach scheduling ───────────────────────────────────────────────────────

  Future<void> _triggerCoach({bool forceReschedule = false}) async {
    final coachEnabled = ref.read(coachEnabledProvider);
    if (!coachEnabled) {
      await BrutalCoachService().cancelAll();
      return;
    }

    final activeWeekdays = await ref
        .read(activeWeekdaysProvider.future)
        .timeout(const Duration(seconds: 2), onTimeout: () => null);

    if (activeWeekdays != null &&
        !activeWeekdays.contains(DateTime.now().weekday)) {
      await BrutalCoachService().cancelAll();
      return;
    }

    final savedSeconds = await ref
        .read(todayStudySecondsProvider.future)
        .timeout(const Duration(seconds: 2), onTimeout: () => 0);

    final liveSeconds = ref.read(timerProvider).elapsedSeconds;
    final streak = ref.read(streakProvider).valueOrNull ?? 0;
    final settings = ref.read(appSettingsProvider);

    final preferredHour = await ref
        .read(preferredStudyHourProvider.future)
        .timeout(const Duration(seconds: 2), onTimeout: () => null);

    final weakGap = await ref
        .read(weakSubjectGapProvider.future)
        .timeout(const Duration(seconds: 2), onTimeout: () => null);

    unawaited(BrutalCoachService().evaluateAndPunish(
      currentSeconds: savedSeconds + liveSeconds,
      targetSeconds: settings.dailyTargetSeconds,
      forceReschedule: forceReschedule,
      streak: streak,
      preferredHour: preferredHour,
      examDate: settings.examDate,
      weakSubject: weakGap?.subject,
      weakSubjectGapDays: weakGap?.gapDays,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(shellIndexProvider);

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: AnimatedSwitcher(
        duration: AppDurations.medium,
        switchInCurve: AppCurves.enter,
        switchOutCurve: AppCurves.exit,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.015),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(currentIndex),
          child: _pages[currentIndex],
        ),
      ),
      bottomNavigationBar: _BottomNav(
        currentIndex: currentIndex,
        onTap: (index) {
          if (index != currentIndex) {
            HapticFeedback.selectionClick();
            ref.read(shellIndexProvider.notifier).state = index;
          }
        },
      ),
    );
  }
}

// ─── Bottom Navigation Bar ────────────────────────────────────────────────────
class _BottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const _BottomNav({required this.currentIndex, required this.onTap});

  static const _items = [
    _NavItem(
        icon: Icons.grid_view_rounded,
        activeIcon: Icons.grid_view_rounded,
        label: 'Dashboard'),
    _NavItem(
        icon: Icons.timer_outlined,
        activeIcon: Icons.timer_rounded,
        label: 'Timer'),
    _NavItem(
        icon: Icons.check_circle_outline_rounded,
        activeIcon: Icons.check_circle_rounded,
        label: 'Goals'),
    _NavItem(
        icon: Icons.bar_chart_outlined,
        activeIcon: Icons.bar_chart_rounded,
        label: 'Analytics'),
    _NavItem(
        icon: Icons.more_horiz_rounded,
        activeIcon: Icons.more_horiz_rounded,
        label: 'More'),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.bgPrimary,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.sm,
            AppSpacing.base,
            AppSpacing.sm,
          ),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: AppColors.bgCard,
              borderRadius: BorderRadius.circular(AppRadius.xl),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: List.generate(
                _items.length,
                (index) => Expanded(
                  child: _NavButton(
                    item: _items[index],
                    isActive: currentIndex == index,
                    onTap: () => onTap(index),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _NavItem(
      {required this.icon, required this.activeIcon, required this.label});
}

class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _NavButton({
    required this.item,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedContainer(
            duration: AppDurations.fast,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: isActive ? AppColors.accentPrimary : Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Icon(
              isActive ? item.activeIcon : item.icon,
              size: 20,
              color: isActive ? Colors.white : AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 2),
          AnimatedDefaultTextStyle(
            duration: AppDurations.fast,
            style: GoogleFonts.dmSans(
              fontSize: 9,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
              color:
                  isActive ? AppColors.accentPrimary : AppColors.textTertiary,
            ),
            child: Text(item.label),
          ),
        ],
      ),
    );
  }
}
