import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/services/app_settings_provider.dart';
import '../../../../core/services/profile_provider.dart';
import '../../../../core/services/streak_freeze_provider.dart';
import 'notifications_screen.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);
    final targetHours = settings.dailyTargetSeconds ~/ 3600;
    final examDateLabel = DateFormat('MMM d, yyyy').format(settings.examDate);
    final freezeState = ref.watch(streakFreezeProvider);
    final remainingFreezes = freezeState.remainingThisMonth(DateTime.now());

    return Scaffold(
      backgroundColor: AppColors.bgPrimary,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.base, AppSpacing.lg, AppSpacing.base, AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Settings',
                      style: GoogleFonts.dmSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      'Manage your preferences',
                      style: GoogleFonts.dmSans(
                        fontSize: 12,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _ProfileCard(),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _SettingsGroup(
                  title: 'Study',
                  items: [
                    _SettingsItem(
                      icon: Icons.timer_outlined,
                      label: 'Daily Target',
                      trailing: '$targetHours hour${targetHours == 1 ? '' : 's'}',
                      color: AppColors.cardPurple,
                      iconColor: AppColors.accentPrimary,
                      onTap: () => _showDailyTargetPicker(context, ref, targetHours),
                    ),
                    _SettingsItem(
                      icon: Icons.calendar_today_outlined,
                      label: 'Exam Date',
                      trailing: examDateLabel,
                      color: AppColors.cardGreen,
                      iconColor: AppColors.success,
                      onTap: () => _showExamDatePicker(context, ref, settings.examDate),
                    ),
                    _SettingsItem(
                      icon: Icons.local_fire_department_rounded,
                      label: 'Streak Freezes',
                      trailing: '$remainingFreezes / ${AppConstants.streakFreezesPerMonth} left',
                      color: AppColors.cardYellow,
                      iconColor: AppColors.warning,
                      onTap: () => _showStreakFreezeSheet(context, ref, freezeState),
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.base)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _AppearanceCard(),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.base)),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: _SettingsGroup(
                  title: 'App',
                  items: [
                    _SettingsItem(
                      icon: Icons.notifications_none_rounded,
                      label: 'Notifications',
                      trailing: '',
                      color: AppColors.cardPeach,
                      iconColor: AppColors.danger,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        );
                      },
                    ),
                    _SettingsItem(
                      icon: Icons.auto_awesome_rounded,
                      label: 'AI Debrief (optional)',
                      trailing: settings.hasGeminiKey ? 'Key set' : 'Not set',
                      color: AppColors.cardPurple,
                      iconColor: AppColors.accentSecondary,
                      onTap: () => _showGeminiKeySheet(context, ref, settings),
                    ),
                    _SettingsItem(
                      icon: Icons.info_outline_rounded,
                      label: 'About CAT OS',
                      trailing: 'v1.0',
                      color: AppColors.surfaceSubtle,
                      iconColor: AppColors.textSecondary,
                      onTap: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'CAT OS',
                          applicationVersion: '1.0.0',
                          applicationLegalese:
                              'Personal operating system for CAT preparation.',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.massive)),
          ],
        ),
      ),
    );
  }

  void _showStreakFreezeSheet(
      BuildContext context, WidgetRef ref, StreakFreezeState freezeState) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final alreadyFrozenToday = freezeState.isFrozen(today);
    final remaining = freezeState.remainingThisMonth(now);

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Streak Freezes',
                  style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'A freeze protects your streak on a day you can\'t study. '
                  'You get ${AppConstants.streakFreezesPerMonth} a month — '
                  '$remaining left this month.',
                  style: GoogleFonts.dmSans(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: AppSpacing.xl),
                SizedBox(
                  width: double.infinity,
                  child: PrimaryButton(
                    label: alreadyFrozenToday
                        ? 'Today is already frozen'
                        : remaining <= 0
                            ? 'No freezes left this month'
                            : 'Use a freeze for today',
                    onPressed: (alreadyFrozenToday || remaining <= 0)
                        ? null
                        : () async {
                            await ref.read(streakFreezeProvider.notifier).freezeToday();
                            if (sheetContext.mounted) Navigator.pop(sheetContext);
                          },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showGeminiKeySheet(BuildContext context, WidgetRef ref, AppSettings settings) {
    final controller = TextEditingController(text: settings.geminiApiKey ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.xl,
            right: AppSpacing.xl,
            top: AppSpacing.xl,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('AI Debrief', style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Completely optional. Mock debriefs already work for free with '
                'no setup. Pasting a free-tier Gemini API key here upgrades '
                'debriefs to reason over your notes, not just tags. Get one '
                'free at aistudio.google.com — this app has no server, so the '
                'key stays only on this device.',
                style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: AppSpacing.base),
              TextField(
                controller: controller,
                obscureText: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Gemini API key',
                ),
              ),
              const SizedBox(height: AppSpacing.base),
              Row(
                children: [
                  if (settings.hasGeminiKey)
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          ref.read(appSettingsProvider.notifier).clearGeminiApiKey();
                          Navigator.pop(sheetContext);
                        },
                        child: const Text('Remove key'),
                      ),
                    ),
                  if (settings.hasGeminiKey) const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Save',
                      onPressed: () {
                        ref.read(appSettingsProvider.notifier).setGeminiApiKey(controller.text);
                        Navigator.pop(sheetContext);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showDailyTargetPicker(BuildContext context, WidgetRef ref, int currentHours) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily target',
                  style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.base),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [1, 2, 3, 4, 5, 6].map((hours) {
                    return ChoiceChip(
                      label: Text('${hours}h'),
                      selected: hours == currentHours,
                      onSelected: (_) {
                        ref.read(appSettingsProvider.notifier).setDailyTargetHours(hours);
                        Navigator.pop(sheetContext);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showExamDatePicker(
      BuildContext context, WidgetRef ref, DateTime currentDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: currentDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(currentDate.year + 3),
    );

    if (picked != null) {
      ref.read(appSettingsProvider.notifier).setExamDate(picked);
    }
  }

}

class _ProfileCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider);

    return ColorCard(
      color: AppColors.cardPurple,
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                profile.initial,
                style: GoogleFonts.dmSans(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accentPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.base),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: GoogleFonts.dmSans(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  profile.subtitle,
                  style: GoogleFonts.dmSans(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showEditProfileSheet(context, ref, profile),
            child: Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md, vertical: AppSpacing.xs),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.full),
              ),
              child: Text(
                'Edit',
                style: GoogleFonts.dmSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accentPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Bug 1.6 fix: profile used to be permanently hardcoded to 'S' / 'CAT
  // Aspirant'. Now editable and persisted to SharedPreferences.
  void _showEditProfileSheet(BuildContext context, WidgetRef ref, ProfileState profile) {
    final nameController = TextEditingController(text: profile.name);
    final subtitleController = TextEditingController(text: profile.subtitle);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.bgCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            left: AppSpacing.xl,
            right: AppSpacing.xl,
            top: AppSpacing.xl,
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom + AppSpacing.xl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Edit profile',
                style: GoogleFonts.dmSans(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: AppSpacing.base),
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Name',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: subtitleController,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Subtitle',
                  hintText: 'e.g. CAT 2026 · IIM Dreamer',
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: 'Save',
                  onPressed: () {
                    final name = nameController.text.trim();
                    final subtitle = subtitleController.text.trim();

                    ref.read(profileProvider.notifier).update(
                          name: name.isEmpty ? profile.name : name,
                          subtitle: subtitle.isEmpty ? profile.subtitle : subtitle,
                        );

                    Navigator.pop(sheetContext);
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One-tap theme switching: each swatch is a self-contained accent+black
/// preview so you can see what a theme looks like without opening it.
/// Tapping applies it immediately -- no confirm dialog, no "apply" button.
/// A thin ring shows which one is currently active.
class _AppearanceCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeThemeId = ref.watch(activeThemeIdProvider);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.base),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Appearance',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(
            'Tap a theme to switch instantly.',
            style: GoogleFonts.dmSans(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: AppSpacing.base),
          SizedBox(
            height: 74,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: AppThemes.all.length,
              separatorBuilder: (_, __) => const SizedBox(width: AppSpacing.md),
              itemBuilder: (context, index) {
                final palette = AppThemes.all[index];
                final isActive = palette.id == activeThemeId;
                return GestureDetector(
                  onTap: () =>
                      ref.read(activeThemeIdProvider.notifier).select(palette),
                  child: Column(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isActive
                                ? palette.accentPrimary
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: ClipOval(
                          // Split swatch: primary accent + secondary accent,
                          // so each circle previews the actual color mix of
                          // that theme, not just one hue against black.
                          child: Row(
                            children: [
                              Expanded(
                                child: Container(color: palette.accentSecondary),
                              ),
                              Expanded(
                                child: Container(color: palette.accentPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      SizedBox(
                        width: 60,
                        child: Text(
                          palette.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.dmSans(
                            fontSize: 9,
                            fontWeight: isActive ? FontWeight.w700 : FontWeight.w400,
                            color: isActive
                                ? AppColors.textPrimary
                                : AppColors.textTertiary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  final String title;
  final List<_SettingsItem> items;

  const _SettingsGroup({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
              left: AppSpacing.xs, bottom: AppSpacing.sm),
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.dmSans(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textTertiary,
              letterSpacing: 1,
            ),
          ),
        ),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: items.asMap().entries.map((entry) {
              final i = entry.key;
              final item = entry.value;
              return Column(
                children: [
                  item,
                  if (i < items.length - 1)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                      child: AppDivider(),
                    ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _SettingsItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final String trailing;
  final Color color;
  final Color iconColor;
  final VoidCallback? onTap;

  const _SettingsItem({
    required this.icon,
    required this.label,
    required this.trailing,
    required this.color,
    required this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.base, vertical: AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Text(
                label,
                style: GoogleFonts.dmSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (trailing.isNotEmpty)
              Text(
                trailing,
                style: GoogleFonts.dmSans(
                  fontSize: 13,
                  color: AppColors.textTertiary,
                ),
              ),
            const SizedBox(width: AppSpacing.xs),
             Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
