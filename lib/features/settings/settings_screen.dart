import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants.dart';
import '../../core/format.dart';
import '../../core/theme/app_palette.dart';
import '../../core/widgets/common.dart';
import '../../core/widgets/controls.dart';
import '../backup/backup_codec.dart';
import '../account/account_screen.dart';
import '../account/account_status.dart';
import '../backup/backup_service.dart';
import '../backup/export_action.dart';
import '../mocks/mocks_provider.dart';
import '../sessions/sessions_provider.dart';
import '../sync/sync_controller.dart';
import '../sync/sync_models.dart';
import '../syllabus/topic_provider.dart';
import '../tasks/tasks_provider.dart';
import '../timer/timer_provider.dart';
import 'exam_date_picker.dart';
import 'settings_provider.dart';

const int _maxImportBytes = 20 * 1024 * 1024;

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _working = false;

  Future<void> _editName() async {
    final controller =
        TextEditingController(text: ref.read(settingsProvider).name);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Your name', style: ctx.text.headlineSmall),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Shown on the Today tab'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Save')),
        ],
      ),
    );
    // Not disposed here: the dialog is still animating out and may rebuild.
    if (result != null) {
      await ref.read(settingsProvider.notifier).setName(result);
    }
  }

  Future<void> _editTarget() async {
    var value = ref.read(settingsProvider).dailyTargetMinutes.toDouble();
    final result = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('Daily focus target', style: ctx.text.headlineSmall),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(formatDuration(value.round() * 60),
                  style: ctx.text.displaySmall),
              Slider(
                value: value,
                min: kMinDailyTargetMinutes.toDouble(),
                max: kMaxDailyTargetMinutes.toDouble(),
                divisions: (kMaxDailyTargetMinutes - kMinDailyTargetMinutes) ~/ 15,
                onChanged: (v) => setLocal(() => value = v),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel')),
            TextButton(
                onPressed: () => Navigator.pop(ctx, value.round()),
                child: const Text('Save')),
          ],
        ),
      ),
    );
    if (result != null) {
      await ref.read(settingsProvider.notifier).setDailyTargetMinutes(result);
    }
  }

  Future<void> _toggleReminder(bool enabled) async {
    final notifier = ref.read(settingsProvider.notifier);
    if (!enabled) {
      await notifier.setReminder(enabled: false);
      return;
    }
    final granted =
        await ref.read(notificationServiceProvider).requestPermission();
    if (!mounted) return;
    if (!granted) {
      showMessage(
        context,
        'Notifications are blocked for CAT OS. Allow them in system settings '
        'to get a reminder.',
      );
      await notifier.setReminder(enabled: false);
      return;
    }
    await notifier.setReminder(enabled: true);
  }

  Future<void> _pickReminderTime() async {
    final s = ref.read(settingsProvider);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: s.reminderMinuteOfDay ~/ 60,
        minute: s.reminderMinuteOfDay % 60,
      ),
      helpText: 'Daily reminder time',
    );
    if (picked != null) {
      await ref.read(settingsProvider.notifier).setReminder(
            enabled: s.reminderEnabled,
            minuteOfDay: picked.hour * 60 + picked.minute,
          );
    }
  }

  Future<void> _export() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await shareBackup(ref);
    } catch (e) {
      if (mounted) showMessage(context, 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _import() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (picked == null || picked.files.isEmpty) return;
      final bytes = picked.files.first.bytes;
      if (bytes == null) {
        if (mounted) showMessage(context, 'Could not read that file.');
        return;
      }
      if (bytes.length > _maxImportBytes) {
        if (mounted) showMessage(context, 'That file is too large to be a CAT OS backup.');
        return;
      }
      final String text;
      try {
        text = utf8.decode(bytes);
      } on FormatException {
        if (mounted) showMessage(context, 'That file is not a CAT OS backup.');
        return;
      }
      final summary = await ref.read(backupServiceProvider).importJson(text);
      if (!mounted) return;
      final parts = <String>[
        '${summary.added} added',
        if (summary.updated > 0) '${summary.updated} updated',
        if (summary.unchanged > 0) '${summary.unchanged} already present',
        if (summary.skipped > 0) '${summary.skipped} invalid skipped',
      ];
      showMessage(context, 'Import complete: ${parts.join(', ')}.');
    } on BackupFormatException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Import failed. Nothing was changed.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteAll() async {
    final signedIn = ref.read(authUserProvider).valueOrNull != null;
    final otherAccount = ref.read(syncProvider).ownerConflict;
    final ok = await confirmDialog(
      context,
      title: 'Delete all data?',
      message: otherAccount
          ? 'This phone holds another account\'s data. It is removed from this '
              'phone and you are signed out. Nothing is deleted from the cloud. '
              'This cannot be undone.'
          : signedIn
          ? 'This permanently removes every session, task, mock and setting '
              'from this phone, from your cloud account and from your other '
              'phones when they next sync. Your account itself stays. Export a '
              'backup first if you might want it back. This cannot be undone.'
          : 'This permanently removes every session, task, mock and '
              'setting stored on this phone. Export a backup first if you might '
              'want it back. This cannot be undone.',
      confirmLabel: 'Delete everything',
      destructive: true,
    );
    if (!ok || !mounted) return;
    setState(() => _working = true);
    final navigator = Navigator.of(context);
    try {
      // Signed in: empties the cloud copy first; if that fails nothing on this
      // phone is touched. Then wipes this phone, running session included.
      await ref.read(syncProvider.notifier).deleteAllData();
      ref.invalidate(sessionsProvider);
      ref.invalidate(tasksProvider);
      ref.invalidate(mocksProvider);
      ref.invalidate(topicProgressProvider);
      // Settings are back to defaults (onboarding not done), so the app root
      // returns to onboarding. Pop any pushed routes down to it.
      navigator.popUntil((r) => r.isFirst);
    } on CloudException catch (e) {
      if (mounted) {
        setState(() => _working = false);
        showMessage(context,
            '${e.message} Deletion did not finish. Try again when online.');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _working = false);
        showMessage(context, 'Could not delete everything: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final s = ref.watch(settingsProvider);
    final examText = s.examDate == null
        ? 'Not set'
        : DateFormat('EEE, d MMM yyyy').format(s.examDate!);
    const chevron = Icon(Icons.chevron_right_rounded);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ContentColumn(
          child: AbsorbPointer(
            absorbing: _working,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                  Gap.screen, 0, Gap.screen, Gap.xxl),
              children: [
                const SectionTitle('Account'),
                ListRow(
                  title: ref.watch(authServiceProvider).isConfigured
                      ? (ref.watch(authUserProvider).valueOrNull == null
                          ? 'Back up and sync'
                          : 'Account and sync')
                      : 'Account',
                  subtitle: describeAccount(
                    configured: ref.watch(authServiceProvider).isConfigured,
                    user: ref.watch(authUserProvider).valueOrNull,
                    sync: ref.watch(syncProvider),
                  ),
                  leading: const Icon(Icons.cloud_outlined),
                  trailing: chevron,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AccountScreen()),
                  ),
                ),
                const SectionTitle('Profile'),
                ListRow(
                  title: 'Name',
                  subtitle: s.name.isEmpty ? 'Not set' : s.name,
                  trailing: chevron,
                  onTap: _editName,
                ),
                ListRow(
                  title: 'CAT exam date',
                  subtitle: examText,
                  trailing: s.examDate == null
                      ? chevron
                      : IconButton(
                          tooltip: 'Clear exam date',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () =>
                              ref.read(settingsProvider.notifier).setExamDate(null),
                        ),
                  onTap: () => pickExamDate(context, ref),
                ),
                ListRow(
                  title: 'Daily focus target',
                  subtitle: formatDuration(s.dailyTargetSeconds),
                  trailing: chevron,
                  onTap: _editTarget,
                ),
                const SectionTitle('Reminder'),
                ListRow(
                  title: 'Daily study reminder',
                  subtitle:
                      'One notification a day. Skipped once you reach your target.',
                  trailing: Switch(
                    value: s.reminderEnabled,
                    onChanged: _toggleReminder,
                  ),
                  onTap: () => _toggleReminder(!s.reminderEnabled),
                ),
                ListRow(
                  enabled: s.reminderEnabled,
                  title: 'Reminder time',
                  subtitle: formatMinuteOfDay(s.reminderMinuteOfDay),
                  trailing: chevron,
                  onTap: s.reminderEnabled ? _pickReminderTime : null,
                ),
                const SectionTitle('Appearance'),
                SegmentBar<ThemeMode>(
                  options: const [
                    (ThemeMode.system, 'System'),
                    (ThemeMode.dark, 'Dark'),
                    (ThemeMode.light, 'Light'),
                  ],
                  value: s.themeMode,
                  onChanged: (v) =>
                      ref.read(settingsProvider.notifier).setThemeMode(v),
                ),
                const SectionTitle('Your data'),
                ListRow(
                  title: 'Export backup',
                  subtitle: 'Save a JSON copy of everything',
                  leading: const Icon(Icons.upload_file_rounded),
                  onTap: _export,
                ),
                ListRow(
                  title: 'Import backup',
                  subtitle: 'Merges with what is on this phone',
                  leading: const Icon(Icons.download_rounded),
                  onTap: _import,
                ),
                ListRow(
                  title: 'Delete all data',
                  titleStyle:
                      context.text.titleMedium!.copyWith(color: p.danger),
                  leading: Icon(Icons.delete_forever_outlined, color: p.danger),
                  onTap: _deleteAll,
                ),
                const SectionTitle('About'),
                ListRow(
                  title: 'Privacy',
                  leading: const Icon(Icons.privacy_tip_outlined),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const _PrivacyScreen()),
                  ),
                ),
                ListRow(
                  title: 'Open-source licenses',
                  leading: const Icon(Icons.description_outlined),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: kAppName,
                    applicationVersion: kAppVersion,
                  ),
                ),
                const ListRow(
                  title: 'Version',
                  subtitle: kAppVersion,
                  divider: false,
                ),
                if (_working)
                  const Padding(
                    padding: EdgeInsets.all(Gap.xl),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyScreen extends StatelessWidget {
  const _PrivacyScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: SafeArea(
        child: ContentColumn(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                Gap.screen, Gap.md, Gap.screen, Gap.xxl),
            children: [
              Text('You decide where your data lives.',
                  style: context.text.headlineMedium),
              const SizedBox(height: Gap.lg),
              Text(
                'Guest mode (the default). Everything you enter (focus '
                'sessions, tasks, mock scores, syllabus progress, your name and '
                'exam date) is stored only on this device. Nothing is sent '
                'anywhere.\n\n'
                'With an account (optional). If you sign in, the same data is '
                'copied to a private area of Google Firebase (Authentication and '
                'Cloud Firestore) so you can back it up and open it on another '
                'phone. Access rules allow only your own account to read or '
                'write it. Your email address is used to sign you in.\n\n'
                'Never: no ads, no analytics, no tracking, and the data is never '
                'shared or sold.\n\n'
                'Control. Export gives you a file only when you ask. Delete all '
                'data removes everything from this phone and, if you are '
                'signed in, from the cloud (empty deletion markers remain so '
                'your other phones delete their copies). Delete account removes your account '
                'and its cloud data.\n\n'
                'Permissions: notifications (running timer, optional reminder) '
                'and internet (only used for sign-in and sync).',
                style: context.text.bodyLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
