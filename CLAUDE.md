# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

CAT OS: an offline-first Flutter (Android) study app for CAT aspirants. SQLite is the source of truth; an optional Firebase account (Spark plan) adds backup and cross-device sync. Riverpod 2, sqflite, SharedPreferences. **No code generation** (no build_runner, freezed, json_serializable). Development is on Windows (PowerShell).

## Commands

```powershell
flutter pub get
flutter analyze                     # must report "No issues found!"
flutter test                        # all tests; no Firebase or device needed
flutter test test/sync_engine_test.dart               # one file
flutter test test/widgets_test.dart --plain-name "ChoiceTag"   # tests matching a name
py tool/verify_sync_sql.py          # (Windows; python3 on CI) runs the real migrations + sync triggers in SQLite
flutter run                         # guest-only build (no Firebase settings)
flutter run --dart-define-from-file=firebase.json     # with accounts and sync
flutter build apk --debug
flutter build apk --release --dart-define-from-file=firebase.json
```

CI (`.github/workflows/ci.yml`, Flutter 3.50.1) runs: `verify_sync_sql.py`, `pub get`, `analyze`, `test`, `build apk --debug`, with no Firebase values.

Firebase settings come only from `--dart-define` (`lib/core/cloud/firebase_config.dart` reads `String.fromEnvironment`). Without them the app runs in guest mode and the account screen shows a "not configured" state. `firebase.json` and `android/key.properties` are git-ignored and contain real values: never commit them, never `git add -f`.

## Architecture (see `docs/ARCHITECTURE.md` for the full version)

- `lib/main.dart` opens prefs and SQLite, builds a `ProviderContainer`, then initialises notifications. `lib/app.dart` chooses onboarding vs shell.
- `lib/core/`: database + migrations (`db/app_database.dart`), shared providers (`todayProvider` rolls over at midnight / on resume), notifications, theme (`AppPalette` semantic tokens), shared widgets, `time/day_utils`.
- `lib/features/<feature>/`: model, repository (writes SQLite directly), Riverpod provider, screens. Pure logic is kept free of Flutter so it is unit-testable: `ActiveSession`, `StudyStats`, `MockInsights`, `TopicProgress`, `BackupCodec`, `SyncEngine`, `day_utils`.

### Key invariants
- **Derived, not stored.** Stats and insights are computed from stored rows on demand; no aggregates are persisted.
- **Timer = timestamps, not ticks.** The active session is one JSON value in SharedPreferences (start/pause timestamps); elapsed time is computed. A corrupt persisted timer is discarded, not crashed on.
- **Calendar days** are `yyyy-MM-dd` strings or computed from local timestamps via `day_utils`. Do not use `Duration(days:)` arithmetic (DST).
- **Every table** has a text primary key plus `created_at` / `updated_at` (epoch ms). Backup import and cloud sync both resolve conflicts by `updated_at`.
- **Notification failures** are caught and logged; they must never break the timer or UI.

### Database migrations
Migrations are numbered `_vN(Database db)` methods in `app_database.dart` (v1 tables, v2 syllabus `topic_progress`, v3 sync change tracking). For a schema change, add the next `_vN` and bump `_schemaVersion`; never edit an existing step. `tool/verify_sync_sql.py` extracts SQL from `app_database.dart` and `lib/features/sync/sync_schema.dart` by regex (`static Future<void> _vN(Database db) async {`, `'''...'''` strings, `const String X = ...`), so keep that source shape. SQL must work on Android's older SQLite: nothing past 3.9 (no UPSERT, no window functions).

### Sync (`lib/features/sync/`, `lib/features/account/`)
Repositories do not know sync exists. Sync observes the database:
1. **Outbox via triggers** (`sync_schema.dart`): three triggers per table write `sync_outbox(tbl, id, op, ts, rev)` on every change; repeated edits collapse into one entry. `sync_meta.applying` disables the triggers while pulled data is written, so it is not echoed back. A new synced table needs its triggers added here.
2. **`SyncEngine`** (pure Dart): pull → apply (last-writer-wins per record by `updated_at`, deletions as tombstones, idempotent) → push. The pull cursor advances only after a successful apply. An outbox entry is cleared only if its `rev` did not change during upload.
3. **Cloud model**: `users/{uid}/records/{table~id}` with fields `t, id, u, del, p, s`. The cursor is the server timestamp `s`, not the client clock. Rules in `firebase/firestore.rules` restrict access to the owner and validate document shape; keep them in step with the document format.
4. **Validation**: cloud records go through the same parsers as backup import (`row_codecs.dart`, `BackupCodec`); malformed records are skipped and counted.
5. **`SyncController`** runs sync passes and account operations (sign-out, replace, account deletion, data deletion) through one queue. A pass runs only when the signed-in user equals the recorded owner (`sync.owner_uid`). Signing in as another account asks merge vs replace, and nothing syncs until the user chooses.
6. **Settings** sync as one record `settings~app` (`settings_sync.dart`). Theme, reminder time and the running timer stay per device.
7. Recurring-task instances use deterministic ids `{templateId}:{day}` so two phones don't create duplicates.

`AuthService` is an interface with Firebase adapters (`firebase_auth_service.dart`, `firestore_cloud_store.dart`); tests use in-memory fakes in `test/helpers/` (`fakes.dart`, `sync_fakes.dart`).

## UI rules (from `DESIGN_SYSTEM.md`)
- Use `AppPalette` semantic tokens; contrast ratios are asserted in `test/palette_contrast_test.dart`. Targets are at least 48 dp; subjects use shape + colour + label; layouts must survive 200 % text scale.
- Never put an expanding widget (`Center`, `Expanded`, `SizedBox.expand`) inside a `Wrap` child. `ChoiceTag` uses `Align(widthFactor: 1, heightFactor: 1)`.
- All snackbars go through `appSnackBar(...)` (`persist: false`). Screens that pop right after showing a message use `showMessageOn(messenger, ...)`, capturing the messenger before navigation.
- Error messages are plain sentences, never error codes.

## Project docs
- `DECISIONS.md`: numbered design decisions (e.g. D20). Check here before reversing a choice.
- `TEST_REPORT.md` / `PROJECT_STATUS.md`: these separate what was actually run from what was only written. When updating them, keep "confirmed" and "written, not run" distinct.
- `CHANGELOG.md`: per-version changes.
