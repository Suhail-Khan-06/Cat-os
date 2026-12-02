import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/providers.dart';
import '../../core/theme/app_palette.dart';
import '../../core/time/day_utils.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../sessions/session_record.dart';
import '../sessions/sessions_provider.dart';
import '../settings/settings_provider.dart';
import '../stats/stats_provider.dart';
import 'timer_provider.dart';

/// "How do I start and stay focused?" One large clock, a ruler for the goal,
/// and one primary action for the current state.
class FocusScreen extends ConsumerStatefulWidget {
  const FocusScreen({super.key});

  @override
  ConsumerState<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends ConsumerState<FocusScreen> {
  bool _sheetOpen = false;

  Future<void> _openFinishSheet() async {
    if (_sheetOpen) return;
    final timer = ref.read(timerProvider);
    if (!timer.isActive) return;
    _sheetOpen = true;
    try {
      // Freeze the clock while the sheet is open.
      if (timer.isRunning) await ref.read(timerProvider.notifier).pause();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => const _FinishSheet(),
      );
    } finally {
      _sheetOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    // "Finish" tapped on the notification.
    ref.listen<int>(finishRequestProvider, (prev, next) {
      if (prev != next) _openFinishSheet();
    });

    // One haptic tap when the session goal is reached.
    ref.listen<AsyncValue<int>>(elapsedSecondsProvider, (prev, next) {
      final goal = ref.read(timerProvider).session?.goalSeconds ?? 0;
      final before = prev?.valueOrNull;
      final now = next.valueOrNull;
      if (goal > 0 &&
          before != null &&
          now != null &&
          before < goal &&
          now >= goal &&
          ref.read(timerProvider).isRunning) {
        HapticFeedback.mediumImpact();
      }
    });

    final timer = ref.watch(timerProvider);
    final setup = ref.watch(focusSetupProvider);
    final session = timer.session;
    final subject = session?.subject ?? setup.subject;
    final goalMinutes =
        session != null ? session.goalSeconds ~/ 60 : setup.goalMinutes;
    final p = context.pal;

    return SafeArea(
      bottom: false,
      child: ContentColumn(
        child: ListView(
          padding:
              const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xxl),
          children: [
            const ScreenTitle('Focus'),
            Wrap(
              spacing: Gap.sm,
              children: [
                for (final s in CatSubject.values)
                  ChoiceTag(
                    label: s.shortName,
                    leading: SubjectMark(s),
                    selected: s == subject,
                    onTap: timer.isActive
                        ? null
                        : () => ref.read(focusSetupProvider.notifier).setSubject(s),
                  ),
              ],
            ),
            const SizedBox(height: Gap.sm),
            Text(
              timer.isRunning
                  ? 'Studying ${subject.fullName}'
                  : timer.isPaused
                      ? 'Paused: ${subject.fullName}'
                      : subject.fullName,
              style: context.text.bodyMedium!.copyWith(color: p.textMuted),
            ),
            const SizedBox(height: Gap.xl),
            _Clock(goalMinutes: goalMinutes, active: timer.isActive),
            const SizedBox(height: Gap.xl),
            if (!timer.isActive) ...[
              Text('Session goal', style: context.text.labelMedium),
              const SizedBox(height: Gap.xs),
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final m in kGoalPresetMinutes)
                    ChoiceTag(
                      label: m == 0 ? 'No goal' : '$m min',
                      selected: m == setup.goalMinutes,
                      onTap: () =>
                          ref.read(focusSetupProvider.notifier).setGoalMinutes(m),
                    ),
                ],
              ),
              const SizedBox(height: Gap.xl),
            ],
            _Controls(onFinish: _openFinishSheet),
            const SizedBox(height: Gap.xl),
            const _TodaySessions(),
          ],
        ),
      ),
    );
  }
}

class _Clock extends ConsumerWidget {
  const _Clock({required this.goalMinutes, required this.active});

  final int goalMinutes;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.pal;
    final elapsed = active ? (ref.watch(elapsedSecondsProvider).valueOrNull ?? 0) : 0;
    final goalSeconds = goalMinutes * 60;
    final reached = goalSeconds > 0 && elapsed >= goalSeconds;
    final progress = goalSeconds > 0
        ? elapsed / goalSeconds
        : (active ? (elapsed % 3600) / 3600 : 0.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          label: 'Elapsed ${formatDuration(elapsed)}',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(formatClock(elapsed), style: context.text.displayLarge),
          ),
        ),
        const SizedBox(height: Gap.md),
        Ruler(
          progress: progress,
          height: 36,
          color: reached ? p.success : null,
          semanticLabel: goalSeconds > 0
              ? 'Progress towards the $goalMinutes minute goal'
              : 'Minutes of the current hour',
        ),
        const SizedBox(height: Gap.sm),
        Text(
          reached
              ? 'Goal reached'
              : goalSeconds > 0
                  ? 'Goal: $goalMinutes min'
                  : 'No goal. The ruler shows each hour.',
          style: context.text.bodyMedium!.copyWith(
            color: reached ? p.success : p.textMuted,
            fontWeight: reached ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({required this.onFinish});
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(timerProvider);
    final notifier = ref.read(timerProvider.notifier);
    final setup = ref.watch(focusSetupProvider);

    if (!timer.isActive) {
      return PrimarySlab(
        label: 'Start session',
        caption: '${setup.subject.shortName} · '
            '${setup.goalMinutes == 0 ? 'no goal' : '${setup.goalMinutes} min'}',
        onPressed: () => notifier.start(
          subject: setup.subject,
          goalSeconds: setup.goalMinutes * 60,
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: timer.isRunning ? notifier.pause : notifier.resume,
            style: OutlinedButton.styleFrom(minimumSize: const Size(64, 64)),
            icon: Icon(timer.isRunning
                ? Icons.pause_rounded
                : Icons.play_arrow_rounded),
            label: Text(timer.isRunning ? 'Pause' : 'Resume'),
          ),
        ),
        const SizedBox(width: Gap.md),
        Expanded(
          child: FilledButton.icon(
            onPressed: onFinish,
            style: FilledButton.styleFrom(minimumSize: const Size(64, 64)),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Finish'),
          ),
        ),
      ],
    );
  }
}

class _TodaySessions extends ConsumerWidget {
  const _TodaySessions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final sessions = ref.watch(sessionsProvider).valueOrNull ?? const [];
    final target = ref.watch(settingsProvider.select((s) => s.dailyTargetSeconds));
    final stats = ref.watch(statsProvider).valueOrNull;
    final todays = sessions.where((s) => isSameDay(s.startedAt, today)).toList();
    final total = stats?.todaySeconds ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionTitle('Today'),
        MetricRow(metrics: [
          Metric(
            value: formatDuration(total),
            label: 'of ${formatDuration(target)} target',
          ),
          Metric(
            value: '${stats?.todaySessionCount ?? 0}',
            label: 'sessions',
          ),
        ]),
        if (todays.isNotEmpty) ...[
          const SizedBox(height: Gap.md),
          for (final s in todays.take(5))
            ListRow(
              title: DateFormat.jm().format(s.startedAt),
              titleStyle: context.text.bodyMedium,
              leading: SubjectTag(s.subject),
              trailing: Text(formatDuration(s.durationSeconds),
                  style: rowValueStyle(context)),
              semanticLabel:
                  '${s.subject.fullName}, ${DateFormat.jm().format(s.startedAt)}, '
                  '${formatDuration(s.durationSeconds)}',
            ),
        ],
      ],
    );
  }
}

// ── Finish sheet ──────────────────────────────────────────────────────────

class _FinishSheet extends ConsumerStatefulWidget {
  const _FinishSheet();

  @override
  ConsumerState<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends ConsumerState<_FinishSheet> {
  final _note = TextEditingController();
  late final int _measuredSeconds;
  late int _durationSeconds;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final s = ref.read(timerProvider).session;
    final measured =
        s == null ? 0 : s.elapsedSeconds(DateTime.now().millisecondsSinceEpoch);
    _measuredSeconds = measured > kMaxSessionSeconds ? kMaxSessionSeconds : measured;
    _durationSeconds = _measuredSeconds;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _tooShort => _measuredSeconds < kMinSessionSeconds;

  void _adjust(int deltaMinutes) {
    final next = (_durationSeconds + deltaMinutes * 60)
        .clamp(kMinSessionSeconds, _measuredSeconds)
        .toInt();
    setState(() => _durationSeconds = next);
  }

  Future<void> _save() async {
    if (_saving || _tooShort) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final active = ref.read(timerProvider).session;
    if (active == null) {
      navigator.pop();
      return;
    }
    setState(() => _saving = true);

    final now = DateTime.now();
    final started = active.startedAt;
    final record = SessionRecord(
      id: active.id,
      subject: active.subject,
      startedAt: started,
      endedAt: now.isBefore(started) ? started : now,
      durationSeconds: _durationSeconds,
      note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      createdAt: now,
      updatedAt: now,
    );

    try {
      // Database first, then clear the timer. If the app dies in between,
      // the restored timer saves again under the same id: no duplicate.
      await ref.read(sessionsProvider.notifier).add(record);
      await ref.read(timerProvider.notifier).clear();
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showMessageOn(messenger,
          'Could not save the session. Nothing was lost: try again.');
      return;
    }

    navigator.pop();
    showMessageOn(messenger,
        'Saved ${formatDuration(record.durationSeconds)} of ${record.subject.shortName}');
  }

  Future<void> _discard() async {
    final navigator = Navigator.of(context);
    final ok = await confirmDialog(
      context,
      title: 'Discard this session?',
      message: 'The ${formatDuration(_measuredSeconds)} you tracked will not be saved.',
      confirmLabel: 'Discard',
      destructive: true,
    );
    if (!ok) return;
    await ref.read(timerProvider.notifier).clear();
    navigator.pop();
  }

  Future<void> _keepGoing() async {
    final navigator = Navigator.of(context);
    await ref.read(timerProvider.notifier).resume();
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final session = ref.watch(timerProvider).session;
    final subject = session?.subject ?? CatSubject.general;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xl + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Finish session', style: context.text.headlineMedium),
            const SizedBox(height: Gap.xs),
            SubjectTag(subject),
            const SizedBox(height: Gap.lg),
            if (_tooShort)
              Text(
                'This session is under a minute, which is too short to save.',
                style: context.text.bodyMedium!.copyWith(color: p.textMuted),
              )
            else ...[
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(formatDuration(_durationSeconds),
                    style: context.text.displayMedium),
              ),
              Text(
                _durationSeconds == _measuredSeconds
                    ? 'Time tracked'
                    : 'Trimmed from ${formatDuration(_measuredSeconds)}',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: Gap.md),
              Wrap(
                spacing: Gap.sm,
                children: [
                  for (final d in const [-5, -1, 1, 5])
                    ChoiceTag(
                      label: d > 0 ? '+$d min' : '$d min',
                      selected: false,
                      onTap: _saving ? null : () => _adjust(d),
                    ),
                ],
              ),
              if (_measuredSeconds > 4 * 3600) ...[
                const SizedBox(height: Gap.md),
                Text(
                  'That is a long session. If you forgot to stop the timer, trim '
                  'it to the time you actually studied.',
                  style: context.text.bodySmall!.copyWith(color: p.danger),
                ),
              ],
              const SizedBox(height: Gap.lg),
              TextField(
                controller: _note,
                enabled: !_saving,
                maxLength: 200,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Note (optional): what did you cover?',
                ),
              ),
            ],
            const SizedBox(height: Gap.md),
            if (!_tooShort)
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving ? const ButtonSpinner() : const Text('Save session'),
              ),
            const SizedBox(height: Gap.sm),
            OutlinedButton(
              onPressed: _saving ? null : _keepGoing,
              child: const Text('Keep going'),
            ),
            TextButton(
              onPressed: _saving ? null : _discard,
              style: TextButton.styleFrom(foregroundColor: p.danger),
              child: const Text('Discard'),
            ),
          ],
        ),
      ),
    );
  }
}
