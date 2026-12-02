import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../dashboard/dashboard_screen.dart';
import '../mocks/mocks_screen.dart';
import '../plan/plan_screen.dart';
import '../stats/stats_screen.dart';
import '../timer/focus_screen.dart';
import '../timer/timer_provider.dart';
import 'shell_provider.dart';

class ShellScreen extends ConsumerWidget {
  const ShellScreen({super.key});

  static const _tabs = <Widget>[
    DashboardScreen(),
    FocusScreen(),
    PlanScreen(),
    MocksScreen(),
    StatsScreen(),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final index = ref.watch(shellIndexProvider);
    final timerActive = ref.watch(timerProvider.select((t) => t.isActive));
    final showMini = timerActive && index != AppTab.focus;

    // A snack bar belongs to the screen that raised it; do not carry it
    // across tabs.
    ref.listen<int>(shellIndexProvider, (prev, next) {
      if (prev != next) ScaffoldMessenger.of(context).hideCurrentSnackBar();
    });

    // "Finish" tapped on the notification: bring the Focus tab forward.
    ref.listen<int>(finishRequestProvider, (prev, next) {
      if (prev != next) ref.read(shellIndexProvider.notifier).go(AppTab.focus);
    });

    return PopScope(
      // Back from any tab other than Today returns to Today; back from Today
      // leaves the app.
      canPop: index == AppTab.today,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) ref.read(shellIndexProvider.notifier).go(AppTab.today);
      },
      child: Scaffold(
        body: IndexedStack(index: index, children: _tabs),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showMini) const _MiniTimer(),
            _AppNavBar(
              index: index,
              onSelected: (i) => ref.read(shellIndexProvider.notifier).go(i),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavSpec {
  const _NavSpec(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

const _navSpecs = <_NavSpec>[
  _NavSpec('Today', Icons.today_outlined, Icons.today_rounded),
  _NavSpec('Focus', Icons.timer_outlined, Icons.timer_rounded),
  _NavSpec('Plan', Icons.checklist_rounded, Icons.checklist_rounded),
  _NavSpec('Mocks', Icons.fact_check_outlined, Icons.fact_check_rounded),
  _NavSpec('Stats', Icons.bar_chart_outlined, Icons.bar_chart_rounded),
];

/// Flat five-item bar. The selected item is marked by a yellow bar on its
/// top edge and a bold label, not by a Material "pill".
class _AppNavBar extends StatelessWidget {
  const _AppNavBar({required this.index, required this.onSelected});
  final int index;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Material(
      key: const ValueKey('app-nav'),
      color: p.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.line)),
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              for (var i = 0; i < _navSpecs.length; i++)
                Expanded(
                  child: _NavItem(
                    spec: _navSpecs[i],
                    selected: i == index,
                    onTap: () => onSelected(i),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final _NavSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final color = selected ? p.text : p.textMuted;
    return Semantics(
      button: true,
      selected: selected,
      label: spec.label,
      excludeSemantics: true,
      onTap: onTap,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 64,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 0,
                child: Container(
                  width: 28,
                  height: 3,
                  color: selected ? p.mark : Colors.transparent,
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(selected ? spec.selectedIcon : spec.icon,
                      size: 24, color: color),
                  const SizedBox(height: 3),
                  Text(
                    spec.label,
                    maxLines: 1,
                    style: context.text.labelSmall!.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Strip above the navigation bar on every tab except Focus while a session
/// exists, so a running or paused timer is never forgotten and can be paused
/// without leaving the current screen.
class _MiniTimer extends ConsumerWidget {
  const _MiniTimer();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(timerProvider);
    final session = timer.session;
    if (session == null) return const SizedBox.shrink();

    final p = context.pal;
    final elapsed = ref.watch(elapsedSecondsProvider).valueOrNull ??
        session.elapsedSeconds(DateTime.now().millisecondsSinceEpoch);
    final running = session.isRunning;
    final notifier = ref.read(timerProvider.notifier);

    return Material(
      color: p.raised,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: p.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: true,
                label: '${session.subject.fullName} session, '
                    '${running ? 'running' : 'paused'}, '
                    '${formatDuration(elapsed)}. Open the timer.',
                excludeSemantics: true,
                onTap: () =>
                    ref.read(shellIndexProvider.notifier).go(AppTab.focus),
                child: InkWell(
                  onTap: () =>
                      ref.read(shellIndexProvider.notifier).go(AppTab.focus),
                  child: SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.only(left: Gap.screen),
                      child: Row(
                        children: [
                          SubjectMark(session.subject),
                          const SizedBox(width: Gap.sm),
                          Text(session.subject.shortName,
                              style: context.text.labelLarge),
                          const SizedBox(width: Gap.md),
                          Text(
                            formatClock(elapsed),
                            style: numberStyle(context, size: 26),
                          ),
                          if (!running) ...[
                            const SizedBox(width: Gap.sm),
                            Text('Paused', style: context.text.bodySmall),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: running ? 'Pause timer' : 'Resume timer',
              onPressed: running ? notifier.pause : notifier.resume,
              iconSize: 28,
              icon: Icon(running ? Icons.pause_rounded : Icons.play_arrow_rounded),
            ),
            const SizedBox(width: Gap.xs),
          ],
        ),
      ),
    );
  }
}
