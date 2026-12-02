# Changelog

All notable changes. Format: [Keep a Changelog](https://keepachangelog.com). Entries say what was **written**; nothing
here claims it was compiled or run unless stated (see `TEST_REPORT.md`).

## [0.5.0] fix3, final (2026-12-02)

Written against the full source (original 0.5.0 plus fix1 and fix2). **Not compiled or run.**

### Fixed: email verification
- **No verification email was ever sent.** Registration only created the account. (Password reset worked because it is a separate call.) Registration now sends the message.
- Account screen shows a "Verify your email" panel for unverified email accounts: send / resend, 60 s cooldown (300 s after "too many requests"), "I've verified", automatic re-check on opening the screen and returning to the app. Sync does not depend on verification, so existing accounts keep working.

### Fixed: sync and account safety
- A sync pass could run during sign-out, replace, account deletion or data deletion. All of these now share one queue, and a pass runs only if the signed-in account owns the data on the phone.
- Replace now checks that the new account can be read **before** removing anything.
- Sign-out with "remove data" and Replace warn when changes were never uploaded.
- A running timer session is cleared when data is removed, so it cannot be saved into another account.
- Failed account deletion left the cloud copy empty. Records are now queued again before deletion starts and re-uploaded if it fails.
- Deleting an account while signed out reported success.
- Deleting a second account released ownership of the first account's data, which would then merge into the next account without asking.
- "Delete all data" removed cloud documents outright, so other phones kept (and could restore) them. It now leaves empty deletion markers.
- Pending Firestore writes are allowed to finish before cloud data is deleted.

### Fixed: restore and Undo
- A new phone's default settings could overwrite the account's name, target and exam date. The cloud copy now wins when a phone is linked.
- Records restored from a backup, or by Undo, kept their old time and could be removed again by an earlier deletion.
- Auto-generated daily tasks could override a deletion or tick made on another phone.
- Undo after deleting a session used a disposed widget reference.
- Text controllers were disposed while their dialog or sheet was still closing (account deletion, name, session note).

### Tests added
`test/account_flows_test.dart` (13: isolation, replace, sign-out during sync, account and data deletion, settings restore, verification cooldown) and one verification widget test. None has been run.

## [0.5.0] fix2, partial (2026-12-02)

Written after your emulator testing of fix1 (analyzer clean, 123 tests passed, 1 failed). **Not compiled or run.** Email verification is still open.

### Fixed
- **ChoiceTag test at 360 dp / 100 % text:** the check forgave 0.5 dp, so a correct wrap (320.2 dp needed, 320.0 dp available) was reported as a fault. It now forgives floating-point noise only. The app layout is unchanged.
- **Onboarding reappearing:** signing out with "remove data" and replacing another account's data reset all settings, including the onboarding flag. The flag is now kept. "Delete all data" still returns to onboarding.
- **Stale sync status:** a sync pass finishing after sign-out or an account switch could overwrite the newer status.

## [0.5.0] fixes after first run (2026-12-02)

First real `flutter analyze` / `flutter test` on v0.5.0 (your output): 0 errors, 0 warnings, 3 infos; 108 tests passed, 4 failed. All seven findings fixed in source; **not re-run yet**.

### Fixed
- **3 onboarding tests** (`first launch shows onboarding`, `finishing onboarding opens the app shell`, `onboarding only offers sign-in when cloud sync is configured`): outdated test expectations, not a UI defect. The form is a scrolling `ListView`, which only builds widgets near the viewport; with the test environment's wider placeholder font the form is taller than the 1000 dp test surface, so "Start studying" (and the sign-in link below it) was not built. The tests now scroll to the end first and still assert that the button and link exist and work.
- **ChoiceTag wrapping test:** the original bug is **not** back. The failure printed tops `[0, 0, 0, 48]`: three tags share the first row and the fourth wrapped because the row was full (about 368 dp needed on a 360 dp test width with placeholder-font metrics; a stacking bug would print `0, 48, 96, 144`). The test's assumption that four tags always fit one row was wrong. It is replaced by checks that do not depend on font metrics (a tag is never wider than its label; a tag starts a new row only if it would not have fitted), run for the real labels of all four selectors at 320 / 360 / 393 / 412 dp and 100 / 130 / 200 % text, plus a control test proving the check detects the old `Center` bug.
- **Latent overflow found while doing this:** `ChoiceTag` used a fixed 40 dp height and a non-wrapping label, so a long label (for example "Poor set selection") at 200 % text on a 320 dp phone could overflow. The label now wraps inside the tag (`Flexible`, `minHeight` instead of `height`). Layout of normal-size tags is unchanged.
- **3 analyzer infos:** `?trailing` null-aware element (`common.dart`), `didChangeAppLifecycleState(AppLifecycleState state)` (`sync_controller.dart`), `FakeAuthService` field made public so it can use an initializing formal (`sync_fakes.dart`).

## [0.5.0] – portfolio edition: bug fixes, optional accounts and sync

Direction change: CAT OS is now a portfolio app, not a Play Store release (D34). **Nothing here has been compiled, analysed or run by me.** What I did execute: the SQL for the sync triggers and applier (`tool/verify_sync_sql.py`, real SQLite, 17 checks), a syntax parse of all Dart files, and heuristic checks. Visual identity unchanged.

### Fixed
- **"Task deleted – Undo" snackbar never disappeared.** Root cause: a `SnackBar` with an action is persistent unless `persist: false` is set. All snackbars now go through `appSnackBar` (4 s, 6 s with an action), and are cleared on tab change.
- **Subject, duration and mock-mistake selectors stacked vertically.** Root cause: `ChoiceTag` centred its label with `Center`, which expands to full width inside a `Wrap`. Replaced with a shrink-wrapping `Align`. Same shared widget fixed every screen that uses it. Widget tests added.

### Added
- **Accounts (optional):** email + password, Google sign-in, guest mode, password reset, sign-out (keep or remove local data), account deletion with re-authentication, export of your data.
- **Cloud backup and cross-device sync** on Firebase Spark (Auth + Firestore): offline-first, last-writer-wins per record, deletions propagate, safe first-time merge of existing data, per-user security rules (`firebase/firestore.rules`).
- **Database v3:** `sync_outbox` + `sync_meta` tables and triggers; additive migration, existing rows are queued for upload.
- `docs/FIREBASE_SETUP.md` (single batched setup and test sequence), `tools/firebase_config.ps1`, `firebase.example.json`, `.vscode/launch.json`.
- Portfolio material: `README.md`, `docs/PORTFOLIO.md`, `docs/architecture.svg|png`.
- Tests: `sync_engine_test.dart` (27), `widgets_test.dart` (3), 4 account tests in `app_smoke_test.dart`, with in-memory fakes (`test/helpers/sync_fakes.dart`).

### Changed
- Settings gets an Account row; Delete all data also deletes the cloud copy when signed in; onboarding copy and privacy text rewritten (guest vs signed-in); `docs/privacy-policy.md` rewritten.
- INTERNET permission declared (sign-in and sync only).

### Removed
- `flutter_launcher_icons` dev dependency and `assets/icon/` (generated icons remain in the Android resources).
- Play Store listing and release checklist moved to `docs/future-distribution/` (kept, marked optional).

## [0.4.0] – full UI/UX redesign ("Instrument" direction)

Nothing in this release has been compiled or run by me, and **no screen has been seen rendered**: all visual statements are design intent until you send the screenshots listed in `DESIGN_SYSTEM.md` section 13. v0.3.0 results were not reported, so v0.3.0 itself is still unconfirmed on your machine. Data, SQLite schema (still v2), providers, backup format, timer and notification logic are unchanged.

### Design system (see `DESIGN_SYSTEM.md`)
- New identity: charcoal surfaces, one highlighter-yellow signal colour, a ruler of tick marks as the one recurring graphic, condensed numerals. Light mode inverts the primary action (ink with a yellow label) so contrast holds on a pale page.
- New semantic palette (`AppPalette`: `bg, surface, raised, line, control, text*, primary/onPrimary, mark, success, danger, subjects`) with contrast ratios computed for every pair; a unit test now asserts them.
- Typography: Barlow Condensed (bundled, SIL OFL 1.1) for numbers and titles, DM Sans for reading. Sentence case everywhere, no all-caps labels.
- No cards: lists are rows with hairlines. The old `AppCard`, `SectionHeader`, `StatBlock`, `ProgressRing` and `SelectablePill` were deleted.
- New shared widgets: `PrimarySlab`, `ListRow`, `Metric`/`MetricRow`, `Ruler`, `SegmentBar`, `ChoiceTag`, `SquareCheck`, `SubjectMark` (shape + colour + label), `ScreenTitle`, `SectionTitle`, `EmptyState`, `LoadError`, `ContentColumn`.

### Screens redesigned
- **Today:** one hero (focus time, daily-target ruler) and a full-width **Start** slab that starts the remembered subject and goal in one tap (was three taps). Then what is due (revisions with inline "Revised / Needs more work", tasks with checkboxes), then the week.
- **Focus:** large left-aligned clock, ruler for the goal, subject and goal as rectangular tags, one primary action per state; finish sheet restyled with the same logic.
- **Plan (new tab, replaces Tasks):** segment switch between Tasks and Syllabus. The standalone Syllabus screen is gone; Today's revision shortcuts open the Syllabus view.
- **Syllabus:** a **revision ladder** (1, 3, 7, 14, 30 d bars) per topic instead of icons, due queue first, per-section progress.
- **Mocks:** latest score as the headline, change since the previous mock, trend with dates, **section comparison bars (new)**, plain-language read-out, flat list.
- **Stats:** period selector with underline, chart with unit, labelled maximum and **daily-target line (new)**, section balance as one stacked bar, consistency grid.
- **Session history, Settings, Mock entry, Onboarding, Privacy:** rebuilt from the same rows, forms and primary slab.
- **Navigation:** flat five-item bar with a yellow top-edge marker; the running timer is a **mini strip above the bar with pause/resume** (replaces the top banner and its padding workaround).
- **App icon, splash, notification:** new "C + ruler" mark (adaptive, legacy and 512 px Play icon in `docs/future-distribution/store/`), splash colour matches the app, notification tinted with the app yellow.

### Fixed (found by reading the v0.3.0 source)
- **Timer digits jittered:** the old theme requested tabular figures from DM Sans, which has no `tnum` feature (checked in the font file; "1" is 328 units wide, "0" 690). Numbers now use Barlow Condensed, which has it.
- **Custom controls had no tap action for TalkBack:** the pills and similar widgets set `excludeSemantics` without an `onTap` action, so a screen reader could not activate them. All custom controls now expose it.
- Chart labels ignored the system font size; they now scale and reserve room.
- Font licences are now registered on the in-app licences page.

### Removed
- Insight "cards" with icons, the progress ring, letter-spaced settings group headers, the top timer banner.

### Tests
- 78 tests (was 64): palette contrast, 200 % text-size render of all tabs, one-tap Start visible, revise-from-Today, syllabus via Plan, axis formatting. None run yet.

## [0.3.0] – syllabus tracker + spaced revision

Baseline for this release: **v0.2.1 was confirmed on your machine** (`pub get` OK, `analyze` 2 infos, 49 tests passed, debug APK built, app launched on the Motorola Edge 40 Neo). v0.3.0 itself has **not** been run by me; see `TEST_REPORT.md`.

### Fixed (from your v0.2.1 output)
- 2 x `prefer_initializing_formals` in `study_stats.dart`: `StudyStats._` now takes the two maps as positional initializing formals.
- Logcat `OnBackInvokedCallback is not enabled`: added `android:enableOnBackInvokedCallback="true"`. The app already handles Back through `PopScope`; this opts in to Android's predictive-back, which targetSdk 36 expects.

### Added
- **Syllabus** (Today -> Revision card -> Syllabus): 38 CAT topics across QA, VARC and DILR (`syllabus_catalog.dart`). Tap a topic -> "Mark as studied today".
- **Spaced revision**: revisions fall due after 1, 3, 7, 14 and 30 days. "Revised" moves to the next interval, "Needs more work" restarts from tomorrow, after the fifth good revision the topic is complete. A late revision counts from the day it was done. The Today screen shows what is due.
- **Database v2** (`topic_progress` table): purely additive migration; your existing sessions, tasks and mocks are untouched. Fresh installs run v1 then v2.
- Backup export/import and "Delete all data" include topic progress. Backups from older versions still import (the new key is optional; `kBackupVersion` stays 1).
- 15 tests: schedule maths, validation, catalog integrity, backup compatibility, and a UI smoke test for marking a topic studied.

### Not changed on purpose
- `file_picker` and `share_plus` still produce the build-time "plugins apply Kotlin Gradle Plugin" warning. It is explicitly non-blocking today. Upgrading means two major-version API rewrites for export/import, and share_plus's own changelog says it still applies the Kotlin plugin unless built-in Kotlin is enabled, so the warning may not even go away (DECISIONS D22).

## [0.2.1] – first fixes from a real Flutter 3.50.1 toolchain

Source of truth: the `flutter pub get / analyze / test / build apk --debug` output you ran on v0.2.0 (Flutter 3.50.1, Dart 3.14.0, Windows). **v0.2.1 has not been re-run by me; see `TEST_REPORT.md`.**

### What v0.2.0 produced on your machine
`pub get` OK · `analyze` 26 issues (3 errors) · `test` 40 passed, `backup_codec_test` did not compile · `build apk --debug` failed (Gradle 8.12 < 9.3.1).

### Fixed
| Problem (from your output) | Root cause | Fix |
|---|---|---|
| `backup_codec.dart:85` error "operator '[]' isn't defined for Object?" (also broke `backup_codec_test.dart`) | `root` is assigned inside a `try`, so Dart drops its promoted type inside the `parse` closure | Bind the validated value to a new `final Map<String, dynamic> map` and use that. No `!`, no cast. |
| `dashboard_screen.dart` "Undefined class AppSettings" (x2) | Missing import | Added `settings/app_settings.dart` import |
| 20 x `deprecated_member_use`: `package:flutter/material.dart` | Flutter 3.50 deprecated the bundled Material library | Migrated every import (20 files) to `package:material_ui/material_ui.dart`; added `material_ui: ^1.12.0`. This is what Flutter's migration guide prescribes (`dart fix --apply --code=migrate_design_widgets` does the same rewrite). No `flutter_localizations` or Cupertino use, so nothing else changes. |
| 2 x `avoid_renaming_method_parameters` (`lifecycle` vs `state`) | Overridden `didChangeAppLifecycleState` parameter name | Renamed to `state`; in `TimerNotifier` the notifier's own state is now read as `this.state` so it is not shadowed |
| `unnecessary_import` of `dart:ui` in `main.dart` | `PlatformDispatcher` already comes from `foundation.dart` | Removed |
| Android build: "Gradle version (8.12.0) is lower than Flutter's minimum 9.3.1" | Flutter 3.50 requires Gradle >= 9.3.1, AGP >= 9.1.1, Kotlin >= 2.4.10 | Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20 (Flutter 3.50's own template versions) |
| Would have failed next: `kotlinOptions {}` is gone in AGP 9 | AGP 9 API change | `kotlin { compilerOptions { jvmTarget = JVM_17 } }`; removed `id("kotlin-android")` from `app/build.gradle.kts` (Flutter's Gradle plugin applies it); added `android.newDsl=false` and `android.builtInKotlin=false` to `gradle.properties` exactly as in Flutter 3.50's template |

### Changed
- `pubspec.yaml`: version `0.2.1+3`; `sdk: >=3.14.0`, `flutter: >=3.50.0`.
- Dependencies were **not** upgraded. `pub get` reported 17 newer-but-incompatible packages; none is needed (see DECISIONS D19).

### Added
- Widget smoke tests (`test/app_smoke_test.dart`, 4 tests) on in-memory fake repositories (`test/helpers/fakes.dart`): first launch shows onboarding; finishing onboarding opens the shell; all five tabs render without exceptions; a task can be added. Written, **not yet run**.

## [0.2.0] – rebuild for production (not yet compiled or run)

The 1.0.0 dev build was rebuilt rather than patched. Reasons are in `DECISIONS.md`.

### Removed (with reason)

| Removed | Why |
|---|---|
| **Gemini / AI debrief** (`google_generative_ai`, API-key sheet in Settings, `mock_debrief_service`) | Needed a user-pasted API key stored in plain SharedPreferences, needed internet (forcing the INTERNET permission and a Data Safety "data shared" disclosure), depended on a free tier that can change or be withdrawn, and added little over the deterministic insights that replaced it. |
| **Heuristic debrief generator** | Free-text output that could contradict the numbers. Replaced by `MockInsights` (pure, tested, explainable: score/percentile delta, weakest section, most common mistake tag). |
| **Isar** (`isar`, `isar_flutter_libs`, `isar_generator`, `build_runner`, `*.g.dart`) | Unmaintained upstream, native `.so` libraries that were a 16 KB page-size risk for Play, and code generation that broke builds. Replaced by `sqflite` (plain SQL, no codegen, versioned migrations). |
| **riverpod_annotation / riverpod_generator** | Codegen with no benefit at this size. Plain `Notifier` / `AsyncNotifier`. |
| **google_fonts** | Downloads fonts at runtime (network, flash of unstyled text, offline failures). DM Sans is now bundled. |
| **flutter_heatmap_calendar** | Third-party widget for one chart. Replaced by a ~100-line `StudyHeatmap` painter. |
| **"Brutal coach" notification engine, accountability copy engine, motivation bank, notification log** (~900 lines) | Many scheduled notifications with shaming copy; high uninstall and review risk, hard to test, exact-alarm dependent. Replaced by **one** optional daily reminder that is skipped once the day's target is met. |
| **Streak freezes** | A constant with partial logic. Streak is now simple and honest: days with at least 10 min of focus. |
| **Hard-coded `defaultExamDate = 2026-11-29`**, "CAT 2026 · IIM Dreamer" profile text | Violated the "no hard-coded CAT dates" rule and was already stale. The user picks their own date; nothing pre-filled. |
| **Permissions**: `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM`, `VIBRATE`, `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` | Play restricts exact-alarm permissions to alarm/calendar apps; battery-optimisation exemption is review-sensitive. Reminders are inexact and need neither. Only `RECEIVE_BOOT_COMPLETED` and `POST_NOTIFICATIONS` remain. |
| **Battery MethodChannel** in `MainActivity` | Unused. `MainActivity` is now a plain `FlutterActivity`. |
| **Goals feature** (`DailyGoal`, goals screen, goal history) | Replaced by **Tasks** (same job, simpler, supports repeating tasks, stored in SQL). |
| **More screen / profile provider** | Folded into a single Settings screen. |
| Stray PDF, `cat_logo.png`, committed `android/build/`, old widget test | Dead weight; the old test did not match the app. |

### Replaced

- Timer: wall-clock timestamp maths (survives process death and backgrounding), idempotent save by session id, minimum 60 s, session note, trim before save. Midnight-spanning sessions are split across days.
- Analytics: pure `StudyStats` (streaks, 7/30/90-day ranges, section balance, heatmap) computed from sessions; no stored aggregates that can drift.
- Theme: one Material 3 `ThemeExtension` palette (dark + light + system), DM Sans, one accent colour.
- Package/app id: `com.example.cat_os` -> `com.suhailkhan.catos` (see D13 — **confirm before first upload**).
- Android: compile/target SDK 36, AGP 8.9.1, Kotlin 2.1.0, Java 17, R8 shrink on, release signing from `key.properties`, build guard against shipping a debug-signed bundle.

### Added

- Today dashboard with user-set exam countdown, daily-target ring, streak, week chart, neglected-section nudge.
- Tasks with swipe-delete + Undo and "repeat every day".
- Mocks: log scores/percentile/section scores/mistake tags; trend chart; insights; edit/delete with Undo.
- Session history grouped by day; edit note; delete with Undo.
- Backup: export JSON via share sheet; import as a validated, transactional **merge** (idempotent).
- Delete all data; in-app privacy text; onboarding (all optional).
- 45 unit tests (written, **not yet run**). CI workflow. Docs.

### Data migration

None. The old app stored data in Isar under another package id; the new build installs as a **separate app** and starts empty. (Dev data only; no production users.)

### Known limitations

- Never compiled in the authoring environment (no Flutter toolchain). Expect small compile errors on first `flutter analyze`.
- Firebase sync is deferred to v1.1 (schema is already sync-ready).
