import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import 'app.dart';
import 'core/cloud/firebase_config.dart';
import 'core/db/app_database.dart';
import 'core/providers.dart';
import 'core/theme/app_theme.dart';
import 'features/account/firebase_auth_service.dart';
import 'features/account/firestore_cloud_store.dart';
import 'features/settings/reminder_sync.dart';
import 'features/sync/sync_controller.dart';
import 'features/timer/timer_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Uncaught async errors must not be silent in debug, and must not crash
  // the release app.
  PlatformDispatcher.instance.onError = (error, stack) {
    if (kDebugMode) debugPrint('Uncaught: $error\n$stack');
    return true;
  };

  _registerFontLicenses();

  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  final SharedPreferences prefs;
  final Database db;
  try {
    prefs = await SharedPreferences.getInstance();
    db = await AppDatabase.open();
  } catch (e) {
    runApp(_StartupError(error: e));
    return;
  }

  final container = ProviderContainer(overrides: [
    prefsProvider.overrideWithValue(prefs),
    databaseProvider.overrideWithValue(db),
    ...await _cloudOverrides(),
  ]);

  runApp(UncontrolledProviderScope(
    container: container,
    child: const CatOsApp(),
  ));

  unawaited(_initNotifications(container));
}

/// Cloud sync is optional. With no Firebase configuration (or if Firebase
/// fails to initialise) the app simply runs as a guest-only app: the default
/// providers are the "not set up" implementations.
Future<List<Override>> _cloudOverrides() async {
  if (!FirebaseConfig.isConfigured) return const [];
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: FirebaseConfig.apiKey,
        appId: FirebaseConfig.appId,
        messagingSenderId: FirebaseConfig.messagingSenderId,
        projectId: FirebaseConfig.projectId,
      ),
    );
    // SQLite is the offline store. A second on-device cache would only
    // duplicate data and hide sync problems.
    FirebaseFirestore.instance.settings =
        const Settings(persistenceEnabled: false);
    return [
      authServiceProvider.overrideWithValue(FirebaseAuthService()),
      cloudStoreFactoryProvider
          .overrideWithValue((uid) => FirestoreCloudStore(uid)),
    ];
  } catch (e) {
    if (kDebugMode) debugPrint('Firebase init failed: $e');
    return const [];
  }
}

/// Adds the bundled fonts' SIL Open Font Licence texts to the licences page.
void _registerFontLicenses() {
  const fonts = {
    'DM Sans': 'assets/fonts/OFL-DMSans.txt',
    'Barlow Condensed': 'assets/fonts/OFL-BarlowCondensed.txt',
  };
  LicenseRegistry.addLicense(() async* {
    for (final entry in fonts.entries) {
      final text = await rootBundle.loadString(entry.value);
      yield LicenseEntryWithLineBreaks([entry.key], text);
    }
  });
}

/// Runs after the first frame is requested so a slow notification plugin can
/// never delay launch. Everything here is best-effort.
Future<void> _initNotifications(ProviderContainer container) async {
  final service = container.read(notificationServiceProvider);
  final timer = container.read(timerProvider.notifier);

  await service.init(onAction: (id) => unawaited(timer.handleNotificationAction(id)));

  // Re-plan reminders now that the plugin is ready.
  container.invalidate(reminderSyncProvider);

  await timer.syncNotification();

  // Cold start from a notification button (e.g. Pause tapped while the
  // process was dead): apply it now that the timer state is restored.
  final launchAction = await service.launchActionId();
  if (launchAction != null) {
    await timer.handleNotificationAction(launchAction);
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('CAT OS could not start',
                    style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 12),
                const Text(
                  'Your data could not be opened. Please restart the app. If '
                  'this keeps happening, free some storage space and try '
                  'again. Your data has not been deleted.',
                ),
                if (kDebugMode) ...[
                  const SizedBox(height: 12),
                  Text('$error'),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
