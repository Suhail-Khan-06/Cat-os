# Test report

Two kinds of evidence are kept apart:
- **User-run** = output you pasted from your machine (Flutter 3.50.1 / Dart 3.14.0 / Windows). Trustworthy.
- **Not run** = I cannot execute Flutter or Gradle in my environment, so nothing I changed after your run is verified yet.

## Current: v0.5.0 fix3, final (automated checks run 2026-12-03)

| Check | Result |
|---|---|
| `python tool/verify_sync_sql.py` (trigger SQL in real SQLite) | **Run by me**: 17/17 passed |
| Syntax parse (tree-sitter) of all Dart files | **Run by me**: parses. Not a compiler |
| `.gitignore` against dummy secret files in a real git repository; scan for keys | **Run by me** (on the pre-fix3 tree; `.gitignore` unchanged since): secrets ignored, no keys found |
| `flutter analyze` | **Run 2026-12-03**: No issues found |
| `flutter test` (138 expected by source count) | **Run 2026-12-03**: 138 passed, 0 failed |
| Everything in the manual sequence below | **Not run** |
| Release APK | **Not built** |

### Final verification sequence
Extract the ZIP over the project (keep your `firebase.json`), then:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
python tool/verify_sync_sql.py
flutter run --dart-define-from-file=firebase.json
```
Expected: no analyzer issues, 138 tests passed, 17/17 SQL checks.

Then on the emulator, with throwaway accounts (use real inboxes you can open):

| # | Do | Expect |
|---|---|---|
| 1 | Create an email account | Verification email arrives (check Spam); resend button counts down |
| 2 | Open the link, return to the app, open Account (tap "I've verified" if still shown) | Panel disappears |
| 3 | Set your name and exam date, add a task, **Sync now** | Documents appear under `users/<uid>/records` |
| 4 | Sign out with "Also remove this data" | No onboarding; data and name are gone |
| 5 | Sign in again | Task, name and exam date return |
| 6 | Sign out (keep data), sign in with a second account, choose **Replace** | Second account's data only; first account's documents unchanged |
| 7 | Clear the app's storage in Android settings, launch, "Already have an account? Sign in" with the **first** account | Its task, name and exam date return, onboarding skipped |
| 8 | **Settings → Delete all data** while signed in | Documents show `del: true`, `p: null`; onboarding appears |
| 9 | Add a task. In airplane mode, **Delete account and cloud data** | "Your account was not deleted." |
| 10 | Back online, delete again (once with an email account, once with Google) | User gone from Authentication, `records` empty, phone data kept |

### Release APK check
```powershell
flutter build apk --release --dart-define-from-file=firebase.json
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
Open it and repeat steps 3 to 5, plus Google sign-in. Release builds shrink code (R8), which can break things a debug build does not.

## History: v0.5.0 fix1 (user-run, 2026-12-02)

Sections from here on are history; their "not run" statements describe the state at the time.

| Check | Result |
|---|---|
| `flutter analyze` | No issues |
| `flutter test` | 123 passed, 1 failed: ChoiceTag wrap check, 360 dp at 100 % text |
| Android emulator + Firebase Spark: Google Sign-In, login persistence, sign-out | Passed |
| Email registration and login, incorrect password | Passed |
| Password reset email | Delivered |
| Email verification message on registration | **Not received (open)** |
| Guest mode and local persistence | Passed |
| Account switching and replace flow | Passed; onboarding appeared again (addressed in fix2) |
| Firestore document creation and deletion markers | Passed |
| Offline-to-online synchronisation | Passed |

Not fully verified manually: account deletion, cloud restoration, account isolation. Not tested: release APK.

### fix2, partial: not run (superseded by fix3 above)
| Check | Result |
|---|---|
| Syntax parse (tree-sitter) of the two changed Dart files | Parses. Not a compiler |
| `flutter analyze`, `flutter test` | **Not run**. Do not assume 124/124 until you have run it |
| Onboarding stays done after sign-out with "remove data" / replace | **Not run**. No automated test added |
| "Delete all data" still returns to onboarding | **Not run** |

## v0.2.0: results from your machine (user-run)

| Command | Result |
|---|---|
| `flutter pub get` | Success (17 packages have newer versions outside constraints; informational) |
| `flutter analyze` | 26 issues: 3 errors (`backup_codec.dart:85`, `dashboard_screen.dart:100` and `:181`), 20 deprecated-import warnings, 3 infos |
| `flutter test` | 40 passed; `backup_codec_test.dart` failed to compile (caused by the `backup_codec.dart` error). `day_utils`, `study_stats`, `active_session`, `mock_insights`, `format` all passed. |
| `flutter doctor -v` | No issues. Android SDK 36.0.0, build-tools 36.0.0, JDK 21 (Android Studio JBR), licences accepted |
| `flutter build apk --debug` | **Failed**: project Gradle 8.12.0 < Flutter's minimum 9.3.1 |
| Launch on device | Not reached |

## v0.2.1: results from your machine (user-run)

| Command | Result |
|---|---|
| `flutter pub get` | Success. Added `material_ui 1.12.0`; 17 packages still have newer versions outside constraints (informational) |
| `flutter analyze` | 2 infos (`prefer_initializing_formals`, `study_stats.dart`), 0 errors, 0 warnings |
| `flutter test` | **49 passed**, all passed |
| `flutter build apk --debug` | **Success** (323 s first build). Warning: `file_picker`, `share_plus` apply the Kotlin Gradle Plugin (non-blocking, see DECISIONS D22) |
| `flutter run` on Motorola Edge 40 Neo | **Launched**. App installed and ran; logcat showed the debug-mode "Skipped N frames" at startup and `OnBackInvokedCallback is not enabled` (fixed in 0.3.0). No exceptions in the pasted log. |

Not yet checked by anyone: the manual device checklist below, and a release build.

## v0.3.0: status (all **not run** by me)

| Check | Status |
|---|---|
| `flutter analyze` | **Not run**. Expected: the 2 infos are fixed |
| `flutter test` (64 tests) | **Not run**. 15 new: 13 topic-progress/catalog, 1 backup compatibility, 1 UI smoke |
| `flutter build apk --debug` | **Not run** |
| Upgrade of an existing v1 database to v2 on your phone | **Not run**. Install over the existing debug app (do not uninstall) to test it for real |

## v0.4.0 (redesign): status (all **not run** by me)

| Check | Status |
|---|---|
| Syntax check of all 61 Dart files (tree-sitter Dart grammar) | **Run by me**: 0 syntax errors. This is a parser, not a compiler: it proves nothing about types, imports or API names |
| Heuristic checks (unused imports, promotion, `state` shadowing) | **Run by me**: no findings. Also not a compiler |
| `flutter analyze` | **Not run**. Risk: API names in the rewritten theme (`Switch`, `Slider`, `ColorScheme` parameters), `TextScaler` use in chart painters |
| `flutter test` (78 by source count) | **Not run**. 14 new/changed: 10 palette-contrast cases (5 checks x 2 themes), 3 smoke (one-tap Start, revise from Today, 200 % text on all tabs), 1 `formatAxisHours` |
| `flutter build apk --debug` | **Not run** |
| Any screen seen rendered, either theme | **Not done by anyone**. Pending your screenshots (checklist: `DESIGN_SYSTEM.md` section 13) |
| Launcher icon / splash on a device | **Not done**. I viewed the generated icon PNG only |

Known test limits: no widget test starts the timer (it would leave a pending `Future.delayed`), so Start -> Focus is only checked up to the visible "Start session" state; the mini-timer strip and its pause/resume are untested by automation.

The 200 % text test is the one most likely to fail for a real reason (overflow). If it fails, send the output; that is a layout bug to fix, not a test to loosen.

## v0.5.0: first run on your machine (user-run, 2026-12-02)

| Command | Result |
|---|---|
| `flutter pub get` | Success |
| `flutter analyze` | 0 errors, 0 warnings, 3 infos (`use_null_aware_elements` in `common.dart`, `avoid_renaming_method_parameters` in `sync_controller.dart`, `prefer_initializing_formals` in `sync_fakes.dart`) |
| `flutter test` | 108 passed, 4 failed (3 onboarding smoke tests, 1 ChoiceTag wrap test). Diagnosis and fixes: CHANGELOG "0.5.0 fixes after first run". The fixes are written and syntax-checked by me only; **not re-run**. |

Everything else in v0.5.0 that passed in that run, including the 27 sync-engine tests, the account smoke tests, the palette contrast test and the 200 % text test on every tab, now has a user-run result. Still never run by anyone: Firebase sign-in, two-phone sync, Firestore rules, the release APK, the v2 to v3 migration on a device.

## v0.5.0: status

**Executed by me (the only things I actually ran):**

| Check | Result |
|---|---|
| `python tool/verify_sync_sql.py`: SQL parsed out of the Dart source: upgrade seeds existing rows, insert/update/delete triggers, one outbox entry per record, `rev`, delete + Undo collapse, `applying` switch, clearing an entry changed during a push, fresh == upgraded schema, 15 triggers, wipe; run in real SQLite | 17/17 checks passed. This verifies the SQL only, not the Dart code that issues it |
| Syntax parse of all 79 Dart files (tree-sitter Dart grammar) | 0 syntax errors. A parser, not a compiler |
| Heuristic checks (unused imports, name shadowing) | No findings. Not a compiler |
| Real Dart SDK (`dart analyze`, `dart test`) | **Not possible**: running a downloaded SDK was blocked by the sandbox policy, so I did not retry. Nothing below has an analyzer or test result |

**Not run (written):** `flutter analyze`, `flutter test`, debug and release APK, upgrade v2 -> v3 on a device, sign-in, sync between two phones, Firestore rules, release/R8 build, screenshots.

New tests (declared, never executed): `sync_engine_test.dart` (27: remote-decision table; two-device edit conflicts; deletion vs edit; Undo after delete; failed push keeps entries; edit during upload is not lost; corrupt records skipped; bogus timestamp; recurring-task slot collision; 1,000 records in batches; keep-local; offline older edit; settings sync; status/auth message text), `widgets_test.dart` (3: two `ChoiceTag` wrap tests, snackbar dismissal), and 4 in `app_smoke_test.dart` (guest build, onboarding sign-in link, sign in and out, wrong password), all on in-memory fakes (`test/helpers/sync_fakes.dart`), so none needs Firebase.

Declared test cases by file (grep count, v0.5.0): active_session 7, app_smoke 12, backup_codec 6, day_utils 11, format 6, mock_insights 7, palette_contrast 5 (10 cases across two themes at run time), study_stats 10, sync_engine 27, topic_progress 13, widgets 3 = 107.

Not covered by automation: real Firestore, Google sign-in, the Account screen on a phone, notifications, the real SQLite migration through `sqflite` in Dart.

### Added manual checklist (cloud)
See the 14-row table in `docs/FIREBASE_SETUP.md` section 7. Also: release APK installs over a debug install only if both use the same signing key, otherwise uninstall first (you lose local data, so export a backup first).

## Tests (`test/`)

| File | Tests | Covers | v0.2.0 result |
|---|---|---|---|
| `day_utils_test.dart` | 11 | day maths, DST, week start, day keys, midnight split | passed (user-run) |
| `study_stats_test.dart` | 10 | streaks, ranges, section totals | passed (user-run) |
| `active_session_test.dart` | 7 | timer maths, persistence, corrupt data | passed (user-run) |
| `mock_insights_test.dart` | 7 | deltas, weakest section, tags | passed (user-run) |
| `format_test.dart` | 6 | formatting, heatmap levels, axis hours | 5 passed (user-run); +1 new, not run |
| `backup_codec_test.dart` | 6 | round-trip incl. topic progress, bad files, skipped rows, pre-0.3 backups | 5 passed in 0.2.1 (user-run); +1 new, not run |
| `app_smoke_test.dart` | 8 | launch -> onboarding -> shell -> all tabs -> add a task -> syllabus via Plan -> Start from Today -> revise from Today -> 200 % text, on in-memory fake repositories | 4 passed in 0.2.1 (user-run); 4 new/changed, not run |
| `palette_contrast_test.dart` (new) | 10 | WCAG ratios for text, accents, subject colours, controls, primary label, in dark and light | not run |
| `topic_progress_test.dart` (new) | 13 | revision schedule, restart, late review, validation, catalog integrity | not run |

Not covered by automated tests: the real SQLite layer and the v1->v2 migration, import transaction, notification scheduling, the timer UI flow, backup export/import UI.

## Manual device checklist

Run after `flutter run` works. Report only failures.

Timer
- [ ] Start session, lock phone 5 min, unlock: elapsed correct.
- [ ] Swipe app away from recents while running; reopen: still running, correct time, notification present.
- [ ] Pause / Resume / Finish from the notification (foreground, background, app killed).
- [ ] Finish under 60 s is refused; trim works; note saved; Discard asks confirmation.
- [ ] Session across midnight: each day gets its share.
- [ ] Phone clock moved backwards mid-session: time never negative.

Data
- [ ] Add / toggle / delete task with Undo; repeating task appears next day; "Stop repeating" works.
- [ ] Log a mock with only a percentile; with negative section scores; edit; delete + Undo.
- [ ] Export, Delete all data, import: everything returns. Import twice: no duplicates.
- [ ] Import a non-backup file: friendly error, nothing changed.
- [ ] Delete all data returns to onboarding.

Reminders / permissions
- [ ] Enable reminder: permission prompt; deny -> switch returns to off with message.
- [ ] Reminder arrives within a few minutes of the set time; none after reaching the daily target.
- [ ] Reboot: reminder still scheduled. (Motorola: also check Battery -> App battery usage -> CAT OS = Unrestricted if reminders are late.)
- [ ] Guest mode: with airplane mode on, the whole app works and no sync error appears.

UI
- [ ] Light / dark / system; 200 % font scale; TalkBack reads timer, rings, charts.
- [ ] Edge-to-edge (Android 15+): nothing hidden behind status or navigation bars.
- [ ] Back button / back gesture: any tab -> Today -> exits.

Syllabus (new in 0.3.0)
- [ ] Install over the existing app: your earlier sessions, tasks and mocks are still there.
- [ ] Today -> Revision -> Syllabus: mark a topic studied; it shows "due tomorrow". Change the phone date forward one day (or wait): it appears under "Due for revision" on Today and in Syllabus; "Revised" moves it to "due in 3 days".
- [ ] Export, Delete all data, import: topic progress returns.
