import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants.dart';
import 'core/theme/app_theme.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/settings/reminder_sync.dart';
import 'features/settings/settings_provider.dart';
import 'features/shell/shell_screen.dart';
import 'features/sync/sync_controller.dart';

class CatOsApp extends ConsumerWidget {
  const CatOsApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final onboarded =
        ref.watch(settingsProvider.select((s) => s.onboardingDone));
    // Keeps scheduled reminders consistent with settings and progress.
    ref.watch(reminderSyncProvider);
    // Keeps cloud sync running while the app is open (a no-op for guests).
    ref.watch(syncProvider);

    return MaterialApp(
      title: kAppName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      home: onboarded ? const ShellScreen() : const OnboardingScreen(),
    );
  }
}
