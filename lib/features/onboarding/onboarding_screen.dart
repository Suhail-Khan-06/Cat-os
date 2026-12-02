import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/common.dart';
import '../account/account_screen.dart';
import '../settings/exam_date_picker.dart';
import '../settings/settings_provider.dart';
import '../sync/sync_controller.dart';
import '../timer/timer_provider.dart';

/// One screen, four optional answers. Nothing here blocks the user:
/// every field has a sensible default and can be changed later in Settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _name = TextEditingController();
  int _targetMinutes = kDefaultDailyTargetMinutes;
  bool _reminder = false;
  bool _finishing = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_finishing) return;
    setState(() => _finishing = true);
    final n = ref.read(settingsProvider.notifier);
    await n.setName(_name.text);
    await n.setDailyTargetMinutes(_targetMinutes);

    if (_reminder) {
      final granted =
          await ref.read(notificationServiceProvider).requestPermission();
      await n.setReminder(enabled: granted);
    }
    await n.completeOnboarding();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final settings = ref.watch(settingsProvider);
    final exam = settings.examDate;

    return Scaffold(
      body: SafeArea(
        child: ContentColumn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                Gap.screen, Gap.xxl, Gap.screen, Gap.xl),
            children: [
              Text('CAT OS',
                  style: context.text.headlineSmall!.copyWith(color: p.mark)),
              const SizedBox(height: Gap.sm),
              Semantics(
                header: true,
                child: Text('Study with a plan,\nnot a guess.',
                    style: context.text.headlineLarge!.copyWith(fontSize: 52, height: 0.98)),
              ),
              const SizedBox(height: Gap.md),
              Text(
                'A focus timer, daily tasks, revision reminders and a mock '
                'tracker for CAT. It works offline, and your data stays on '
                'your phone unless you choose to back it up.',
                style: context.text.bodyLarge!.copyWith(color: p.textMuted),
              ),
              const SizedBox(height: Gap.xxl),
              TextField(
                controller: _name,
                maxLength: 30,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'What should we call you? (optional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: Gap.xl),
              Text('Your CAT date', style: context.text.headlineSmall),
              const SizedBox(height: Gap.xs),
              Text(
                'Check iimcat.ac.in for the official date. You can skip this and '
                'add it later.',
                style: context.text.bodySmall,
              ),
              const SizedBox(height: Gap.md),
              OutlinedButton.icon(
                onPressed: () => pickExamDate(context, ref),
                icon: const Icon(Icons.event_rounded),
                label: Text(exam == null
                    ? 'Set exam date'
                    : DateFormat('EEE, d MMM yyyy').format(exam)),
                style: OutlinedButton.styleFrom(alignment: Alignment.centerLeft),
              ),
              const SizedBox(height: Gap.xl),
              Row(
                children: [
                  Expanded(
                    child: Text('Daily focus target',
                        style: context.text.headlineSmall),
                  ),
                  Text(formatDuration(_targetMinutes * 60),
                      style: context.text.headlineMedium),
                ],
              ),
              Slider(
                value: _targetMinutes.toDouble(),
                min: kMinDailyTargetMinutes.toDouble(),
                max: kMaxDailyTargetMinutes.toDouble(),
                divisions: (kMaxDailyTargetMinutes - kMinDailyTargetMinutes) ~/ 15,
                label: formatDuration(_targetMinutes * 60),
                semanticFormatterCallback: (v) => formatDuration(v.round() * 60),
                onChanged: (v) => setState(() => _targetMinutes = v.round()),
              ),
              ListRow(
                title: 'Remind me to study each evening',
                subtitle: 'You can change the time in Settings.',
                divider: false,
                trailing: Switch(
                  value: _reminder,
                  onChanged: (v) => setState(() => _reminder = v),
                ),
                onTap: () => setState(() => _reminder = !_reminder),
              ),
              const SizedBox(height: Gap.xl),
              PrimarySlab(
                label: 'Start studying',
                icon: Icons.arrow_forward_rounded,
                onPressed: _finishing ? null : _finish,
              ),
              if (ref.watch(authServiceProvider).isConfigured)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _finishing
                        ? null
                        : () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                  builder: (_) => const AccountScreen()),
                            ),
                    child: const Text('Already have an account? Sign in'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
