import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/services/brutal_coach_service.dart';
import '../../../../core/services/notification_log_service.dart';
import '../../../dashboard/providers/dashboard_provider.dart';

const _coachEnabledKey = 'coach_enabled';

final coachEnabledProvider =
    StateNotifierProvider<CoachEnabledNotifier, bool>(
  (ref) => CoachEnabledNotifier(),
);

class CoachEnabledNotifier extends StateNotifier<bool> {
  CoachEnabledNotifier() : super(true) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_coachEnabledKey) ?? true;
  }

  Future<void> setEnabled(bool value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_coachEnabledKey, value);
    if (!value) {
      await BrutalCoachService().cancelAll();
    }
  }
}

/// Bug 1.3 fix: the dashboard's notification bell used to go nowhere. It now
/// opens this screen, which gives real control over the accountability
/// notifications instead of being a dead icon.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  int _quietStart = 8;
  int _quietEnd = 22;

  @override
  void initState() {
    super.initState();
    _loadQuietHours();
  }

  Future<void> _loadQuietHours() async {
    final (start, end) = await BrutalCoachService().getQuietHours();
    if (mounted) {
      setState(() {
        _quietStart = start;
        _quietEnd = end;
      });
    }
  }

  String _formatHour(int hour) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final display = hour % 12 == 0 ? 12 : hour % 12;
    return '$display:00 $period';
  }

  @override
  Widget build(BuildContext context) {
    final coachEnabled = ref.watch(coachEnabledProvider);
    final quietHoursValid = _quietEnd > _quietStart;

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: GoogleFonts.dmSans(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.base),
          children: [
            const _SectionLabel('Coach settings'),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: coachEnabled,
                onChanged: (value) {
                  ref.read(coachEnabledProvider.notifier).setEnabled(value);
                },
                activeColor: AppColors.accentPrimary,
                secondary: _NotifIcon(
                  icon: Icons.bolt_rounded,
                  active: coachEnabled,
                ),
                title: Text(
                  'Accountability coach',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  'Nudges you when you fall behind on your daily target, '
                  'and tapers off automatically once you build a long streak.',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.base),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.base),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _NotifIcon(icon: Icons.dark_mode_rounded, active: true),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Quiet hours',
                              style: GoogleFonts.dmSans(
                                  fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Coach notifications only fire inside this window.',
                              style: GoogleFonts.dmSans(
                                  fontSize: 12, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.base),
                  Row(
                    children: [
                      Expanded(
                        child: _HourDropdown(
                          label: 'From',
                          hour: _quietStart,
                          formatHour: _formatHour,
                          onChanged: (value) async {
                            setState(() => _quietStart = value);
                            await BrutalCoachService()
                                .setQuietHours(start: value, end: _quietEnd);
                          },
                        ),
                      ),
                      const SizedBox(width: AppSpacing.base),
                      Expanded(
                        child: _HourDropdown(
                          label: 'To',
                          hour: _quietEnd,
                          formatHour: _formatHour,
                          onChanged: (value) async {
                            setState(() => _quietEnd = value);
                            await BrutalCoachService()
                                .setQuietHours(start: _quietStart, end: value);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Live summary so the window is legible at a glance
                  // instead of two separate dropdown values.
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: quietHoursValid
                          ? AppColors.successSubtle
                          : AppColors.dangerSubtle,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          quietHoursValid
                              ? Icons.check_circle_outline_rounded
                              : Icons.error_outline_rounded,
                          size: 14,
                          color: quietHoursValid
                              ? AppColors.success
                              : AppColors.danger,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            quietHoursValid
                                ? 'Active window: ${_formatHour(_quietStart)} – ${_formatHour(_quietEnd)}'
                                // BUG FIX: "From" >= "To" used to silently
                                // schedule zero notifications with nothing
                                // telling you why. This window doesn't wrap
                                // past midnight, so warn instead.
                                : '"To" must be later than "From" — no reminders will be scheduled until it is',
                            style: GoogleFonts.dmSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: quietHoursValid
                                  ? AppColors.success
                                  : AppColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.base),
            // "Perfect time to push" made visible -- shows the person what
            // the coach has learned about their study habits, instead of
            // the smart-timing logic being an invisible backend tweak.
            Consumer(
              builder: (context, ref, _) {
                final preferredHourAsync = ref.watch(preferredStudyHourProvider);
                return preferredHourAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (hour) {
                    if (hour == null) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.base),
                      child: AppCard(
                        padding: const EdgeInsets.all(AppSpacing.base),
                        child: Row(
                          children: [
                            _NotifIcon(icon: Icons.schedule_rounded, active: true),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'You usually start studying around '
                                '${_formatHour(hour)}. Reminders are timed '
                                'to land shortly before that.',
                                style: GoogleFonts.dmSans(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
            AppCard(
              padding: EdgeInsets.zero,
              child: SwitchListTile(
                value: true,
                onChanged: null,
                activeColor: AppColors.accentPrimary,
                secondary: _NotifIcon(
                  icon: Icons.favorite_rounded,
                  active: true,
                ),
                title: Text(
                  'Positive nudges',
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  'A friendly ping right after you hit your goal or extend '
                  'your streak. Always on — these are never disabled.',
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            // The bell icon used to just open this settings screen and stop
            // there. It now doubles as a real inbox -- recent nudges that
            // fired, and reminders that are scheduled but haven't yet.
            Row(
              children: [
                const _SectionLabel('History'),
                const Spacer(),
                Consumer(
                  builder: (context, ref, _) {
                    return TextButton(
                      onPressed: () async {
                        await ref
                            .read(notificationLogServiceProvider)
                            .clearAll();
                        ref.invalidate(notificationLogProvider);
                      },
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, 0),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: Text(
                        'Clear',
                        style: GoogleFonts.dmSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Consumer(
              builder: (context, ref, _) {
                final logAsync = ref.watch(notificationLogProvider);
                return logAsync.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, __) => Text(
                    "Couldn't load notification history.",
                    style: GoogleFonts.dmSans(
                      fontSize: 12,
                      color: AppColors.textTertiary,
                    ),
                  ),
                  data: (entries) {
                    if (entries.isEmpty) {
                      return AppCard(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        child: Column(
                          children: [
                            Icon(Icons.notifications_none_rounded,
                                size: 28, color: AppColors.textTertiary),
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              'No notifications yet',
                              style: GoogleFonts.dmSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Nudges and reminders will show up here as '
                              'they fire or get scheduled.',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.dmSans(
                                fontSize: 12,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return _GroupedNotificationList(entries: entries);
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Small caps-style section label, matching the pattern used elsewhere in
/// the app (e.g. dashboard's "Today's Focus").
class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: GoogleFonts.dmSans(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.3,
        color: AppColors.textSecondary,
      ),
    );
  }
}

/// Small tinted icon badge used as a leading element on each settings card,
/// for a bit of visual identity instead of plain text rows.
class _NotifIcon extends StatelessWidget {
  final IconData icon;
  final bool active;
  const _NotifIcon({required this.icon, required this.active});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: active ? AppColors.accentGlow : AppColors.surfaceSubtle,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Icon(
        icon,
        size: 17,
        color: active ? AppColors.accentPrimary : AppColors.textTertiary,
      ),
    );
  }
}

/// Groups notification history entries under "Today" / "Yesterday" / date
/// headers instead of one long undifferentiated list.
class _GroupedNotificationList extends StatelessWidget {
  final List<NotificationLogEntry> entries;
  const _GroupedNotificationList({required this.entries});

  String _dateHeader(DateTime time) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entryDay = DateTime(time.year, time.month, time.day);
    final diff = today.difference(entryDay).inDays;

    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    if (diff == -1) return 'Tomorrow';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${months[time.month - 1]} ${time.day}';
  }

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<NotificationLogEntry>>{};
    for (final entry in entries) {
      grouped.putIfAbsent(_dateHeader(entry.time), () => []).add(entry);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: grouped.entries.map((group) {
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.base),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm, left: 2),
                child: Text(
                  group.key,
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
              ...group.value.map((entry) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: _NotificationLogTile(entry: entry),
                  )),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _NotificationLogTile extends StatelessWidget {
  final NotificationLogEntry entry;

  const _NotificationLogTile({required this.entry});

  String _timeLabel() {
    final h = entry.time.hour % 12 == 0 ? 12 : entry.time.hour % 12;
    final period = entry.time.hour >= 12 ? 'PM' : 'AM';
    return '$h:${entry.time.minute.toString().padLeft(2, '0')} $period';
  }

  String _statusLabel() {
    final isScheduled = entry.kind == NotificationLogKind.scheduled;
    final isFuture = entry.time.isAfter(DateTime.now());

    if (isScheduled && isFuture) return 'Scheduled for ${_timeLabel()}';
    if (isScheduled) return 'Was scheduled for ${_timeLabel()}';
    return 'Sent at ${_timeLabel()}';
  }

  @override
  Widget build(BuildContext context) {
    final isUpcoming = entry.kind == NotificationLogKind.scheduled &&
        entry.time.isAfter(DateTime.now());

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.base),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _NotifIcon(
            icon: isUpcoming
                ? Icons.schedule_rounded
                : (entry.kind == NotificationLogKind.sent
                    ? Icons.check_circle_outline_rounded
                    : Icons.notifications_none_rounded),
            active: !isUpcoming,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  style: GoogleFonts.dmSans(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.body,
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _statusLabel(),
                  style: GoogleFonts.dmSans(
                    fontSize: 11,
                    color: AppColors.textTertiary,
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

class _HourDropdown extends StatelessWidget {
  final String label;
  final int hour;
  final String Function(int) formatHour;
  final ValueChanged<int> onChanged;

  const _HourDropdown({
    required this.label,
    required this.hour,
    required this.formatHour,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: GoogleFonts.dmSans(fontSize: 11, color: AppColors.textTertiary)),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          decoration: BoxDecoration(
            color: AppColors.surfaceSubtle,
            borderRadius: BorderRadius.circular(AppRadius.sm),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: hour,
              isExpanded: true,
              dropdownColor: AppColors.bgCard,
              style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textPrimary),
              items: List.generate(24, (h) => h)
                  .map((h) => DropdownMenuItem(value: h, child: Text(formatHour(h))))
                  .toList(),
              onChanged: (value) {
                if (value != null) onChanged(value);
              },
            ),
          ),
        ),
      ],
    );
  }
}
