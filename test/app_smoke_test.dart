import 'package:cat_os/app.dart';
import 'package:cat_os/core/providers.dart';
import 'package:cat_os/core/time/day_utils.dart';
import 'package:cat_os/features/mocks/mock_repository.dart';
import 'package:cat_os/features/sync/sync_controller.dart';
import 'package:cat_os/features/sessions/session_repository.dart';
import 'package:cat_os/features/syllabus/topic_progress.dart';
import 'package:cat_os/features/syllabus/topic_repository.dart';
import 'package:cat_os/features/tasks/task_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';
import 'helpers/sync_fakes.dart';

/// Launch-level smoke tests: the real app, providers and screens running on
/// in-memory repositories. They exist to catch crashes at startup and when
/// switching tabs, which pure unit tests cannot.
void main() {
  Future<ProviderScope> buildApp({
    required bool onboarded,
    FakeTopicRepository? topics,
    FakeAuthService? auth,
    MemoryCloud? cloud,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (onboarded) 'settings.onboarded': true,
    });
    final prefs = await SharedPreferences.getInstance();
    return ProviderScope(
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        sessionRepositoryProvider.overrideWithValue(FakeSessionRepository()),
        mockRepositoryProvider.overrideWithValue(FakeMockRepository()),
        taskRepositoryProvider.overrideWithValue(FakeTaskRepository()),
        topicRepositoryProvider.overrideWithValue(topics ?? FakeTopicRepository()),
        if (auth != null) ...[
          authServiceProvider.overrideWithValue(auth),
          localSyncStoreProvider.overrideWithValue(MemoryLocalStore()),
          cloudStoreFactoryProvider
              .overrideWithValue((uid) => cloud ?? MemoryCloud()),
        ],
      ],
      child: const CatOsApp(),
    );
  }

  // Tall phone-sized surface (360 x 1000 logical px) instead of the 800 x 600
  // default, so the whole onboarding form is built without scrolling.
  void usePhoneSurface(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  const navKey = ValueKey('app-nav');

  Finder navItem(String label) => find.descendant(
        of: find.byKey(navKey),
        matching: find.text(label),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  // The onboarding form is a scrolling list, and a list only builds what is
  // near the viewport. How tall the form is depends on the font, so tests
  // scroll to the end instead of assuming the last widgets are already built.
  Future<void> scrollToEnd(WidgetTester tester) async {
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -5000));
    await settle(tester);
  }

  testWidgets('first launch shows onboarding', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: false));
    await settle(tester);

    expect(find.textContaining('Study with a plan'), findsOneWidget);
    await scrollToEnd(tester);
    expect(find.text('Start studying'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('finishing onboarding opens the app shell', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: false));
    await settle(tester);

    await scrollToEnd(tester);
    await tester.tap(find.text('Start studying'));
    await settle(tester);

    expect(find.byKey(navKey), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every tab renders without errors', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    for (final label in ['Focus', 'Plan', 'Mocks', 'Stats', 'Today']) {
      await tester.tap(navItem(label));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'tab $label');
    }
  });

  testWidgets('a task can be added from the Plan tab', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    await tester.tap(navItem('Plan'));
    await settle(tester);

    await tester.enterText(find.byType(TextField), 'Read one RC passage');
    await tester.tap(find.byTooltip('Add task'));
    await settle(tester);

    expect(find.text('Read one RC passage'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a topic can be marked as studied from the syllabus', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    await tester.scrollUntilVisible(find.text('Nothing to revise today'), 200);
    await tester.tap(find.text('Nothing to revise today'));
    await settle(tester);
    // The shortcut lands on the syllabus view of the Plan tab.
    expect(find.text('topics started'), findsOneWidget);

    await tester.tap(find.text('Number systems'));
    await settle(tester);
    await tester.tap(find.text('Mark as studied today'));
    await settle(tester);

    expect(find.textContaining('due tomorrow'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Today offers one-tap Start and Focus offers Start session',
      (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    expect(find.text('Start QA'), findsOneWidget);

    await tester.tap(navItem('Focus'));
    await settle(tester);
    expect(find.text('Start session'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a due topic can be revised straight from Today', (tester) async {
    usePhoneSurface(tester);
    final today = dayOf(DateTime.now());
    final now = DateTime.now();
    final topics = FakeTopicRepository()
      ..rows['qa.number_systems'] = TopicProgress(
        topicId: 'qa.number_systems',
        step: 0,
        lastStudiedOn: addDays(today, -1),
        nextDueOn: today,
        createdAt: now,
        updatedAt: now,
      );
    await tester.pumpWidget(await buildApp(onboarded: true, topics: topics));
    await settle(tester);

    expect(find.text('Revise today'), findsOneWidget);
    expect(find.text('Number systems'), findsOneWidget);

    await tester.tap(find.byTooltip('Revised: Number systems'));
    await settle(tester);

    // Step 1 of the ladder: the next revision is in 3 days.
    expect(find.textContaining('due in 3 days'), findsOneWidget);
    expect(topics.rows['qa.number_systems']?.step, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('main screens survive 200 % text size', (tester) async {
    usePhoneSurface(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    for (final label in ['Focus', 'Plan', 'Mocks', 'Stats', 'Today']) {
      await tester.tap(navItem(label));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: '$label at 200 % text');
    }
  });


  testWidgets('guest build: Account explains guest mode and nothing breaks',
      (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: true));
    await settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    expect(find.textContaining('not set up in this build'), findsOneWidget);

    await tester.tap(find.textContaining('not set up in this build'));
    await settle(tester);
    expect(find.text('Guest mode'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding only offers sign-in when cloud sync is configured',
      (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(await buildApp(onboarded: false));
    await settle(tester);
    await scrollToEnd(tester);
    expect(find.text('Start studying'), findsOneWidget);
    expect(find.text('Already have an account? Sign in'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        await buildApp(onboarded: false, auth: FakeAuthService()));
    await settle(tester);
    await scrollToEnd(tester);
    expect(find.text('Already have an account? Sign in'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('sign in with email, see sync status, sign out', (tester) async {
    usePhoneSurface(tester);
    final auth = FakeAuthService();
    await tester.pumpWidget(await buildApp(onboarded: true, auth: auth));
    await settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.textContaining('Guest: data stays'));
    await settle(tester);
    expect(find.text('Back up and sync'), findsWidgets);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('asha@example.com'), findsOneWidget);
    expect(find.textContaining('Synced'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);

    await tester.ensureVisible(find.text('Sign out').first);
    await settle(tester);
    await tester.tap(find.text('Sign out').first);
    await settle(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Sign out'));
    await settle(tester);
    expect(auth.signOuts, 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('creating an account sends one verification email, with resend '
      'after a cooldown', (tester) async {
    usePhoneSurface(tester);
    final auth = FakeAuthService();
    await tester.pumpWidget(await buildApp(onboarded: true, auth: auth));
    await settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.textContaining('Guest: data stays'));
    await settle(tester);
    await tester.tap(find.text('Create account').first);
    await settle(tester);
    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, 'Create account'));
    await settle(tester);

    expect(auth.verificationSends, 1);
    expect(find.text('Verify your email'), findsOneWidget);
    expect(find.textContaining('Resend email ('), findsOneWidget);

    // Let the cooldown run out, one tick at a time.
    for (var i = 0; i < 61; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('Resend email'));
    await settle(tester);
    expect(auth.verificationSends, 2);

    auth.verified = true;
    await tester.tap(find.text("I've verified"));
    await settle(tester);
    expect(find.text('Verify your email'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('wrong password shows a readable error and stays signed out',
      (tester) async {
    usePhoneSurface(tester);
    final auth = FakeAuthService();
    await tester.pumpWidget(await buildApp(onboarded: true, auth: auth));
    await settle(tester);

    await tester.tap(find.byTooltip('Settings'));
    await settle(tester);
    await tester.tap(find.textContaining('Guest: data stays'));
    await settle(tester);

    await tester.enterText(find.widgetWithText(TextFormField, 'Email'), 'asha@example.com');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'wrong-password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await settle(tester);

    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(auth.currentUser, isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
