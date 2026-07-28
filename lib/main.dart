import 'package:cat_os/core/services/brutal_coach_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'features/goals/data/models/daily_goal.dart';
import 'core/theme/app_theme.dart';
import 'features/shell/presentation/screens/shell_screen.dart';
import 'features/timer/data/models/study_session.dart';

late Isar isar;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    print("Failed to load .env file: $e");
  }

  final dir = await getApplicationDocumentsDirectory();

  isar = await Isar.open(
    [
      StudySessionSchema,
      DailyGoalSchema,
    ],
    directory: dir.path,
  );

  // ADD THIS
  await BrutalCoachService().init();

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

  runApp(
    const ProviderScope(
      child: CatOSApp(),
    ),
  );
}

class CatOSApp extends ConsumerWidget {
  const CatOSApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'CAT OS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const ShellScreen(),
    );
  }
}
