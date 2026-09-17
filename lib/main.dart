import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'features/goals/data/models/daily_goal.dart';
import 'core/app_globals.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/shell/presentation/screens/shell_screen.dart';
import 'features/timer/data/models/study_session.dart';

late Isar isar;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final dir = await getApplicationDocumentsDirectory();

  isar = await Isar.open(
    [
      StudySessionSchema,
      DailyGoalSchema,
    ],
    directory: dir.path,
  );

  // Apply any previously-chosen theme before the first frame paints. This
  // is a fast local SharedPreferences read (unlike the notification
  // permission dialog below, which needs a live Activity and can be slow
  // or hang) -- awaiting it here is safe and avoids a visible flash of the
  // default Matiks Green theme before switching to whatever was actually
  // selected, which would otherwise happen on every cold launch.
  final prefs = await SharedPreferences.getInstance();
  final savedThemeId = prefs.getString(themeIdPrefsKey);
  final resolvedTheme = savedThemeId != null
      ? AppThemes.byId(savedThemeId)
      : AppThemes.matiksGreen;
  applyThemePalette(resolvedTheme);

  // Fix: BrutalCoachService().init() used to be awaited here, before
  // runApp(). It requests notification + exact-alarm permissions, which
  // needs a live Activity to show the system permission dialog. On a cold
  // launch from a freshly installed release APK, that dialog can fail to
  // resolve, and since this was awaited before runApp() was ever called,
  // the app never painted a single frame -- it just sat on the native
  // splash screen forever with no error shown.
  //
  // Notification setup now happens after the UI is already on screen (see
  // ShellScreen.initState), wrapped in a timeout, so a slow or stuck
  // permission dialog can never block the app from starting.

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFF0A0A0A),
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Create the ProviderContainer explicitly so we can:
  // 1. Expose it as appProviderContainer for notification action callbacks
  //    (which have no BuildContext or WidgetRef available).
  // 2. Seed the theme provider with the already-resolved id, avoiding the
  //    one-frame flicker that happened when ActiveThemeNotifier started at
  //    the default and corrected itself a frame later.
  appProviderContainer = ProviderContainer(
    overrides: [
      activeThemeIdProvider.overrideWith(
        (ref) => ActiveThemeNotifier(initialId: resolvedTheme.id),
      ),
    ],
  );

  runApp(
    UncontrolledProviderScope(
      container: appProviderContainer,
      child: const CatOSApp(),
    ),
  );
}

class CatOSApp extends ConsumerWidget {
  const CatOSApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // AppColors fields are mutated in place on theme switch (see
    // theme_controller.dart) -- most screens read them directly rather than
    // through a provider, so nothing forces those screens to actually
    // re-run build() on their own when a switch happens. Watching the
    // active theme id here and keying ShellScreen with it forces a full
    // teardown/rebuild of everything below MaterialApp when it changes, so
    // every screen picks up the freshly mutated colors. Keying ShellScreen
    // itself (not MaterialApp) means the Navigator above it -- and any open
    // routes/sheets -- survive a theme switch untouched, and the current
    // bottom-nav tab is preserved too, since shellIndexProvider's state
    // lives in the ProviderContainer, not in ShellScreen's own widget state.
    final themeId = ref.watch(activeThemeIdProvider);

    return MaterialApp(
      title: 'CAT OS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: ShellScreen(key: ValueKey(themeId)),
    );
  }
}
