# CAT OS

**An offline-first study operating system for CAT (MBA entrance) aspirants, with optional cloud sync.** Flutter · Android · SQLite · Firebase (free Spark plan).

![Architecture](docs/architecture.png)

> **Status (v0.5.0).** Sign-in (email and Google), password reset, guest mode, account switching and offline-to-online sync were checked by the author on an Android emulator against a Firebase Spark project. The last round of changes (email verification, sync and deletion safety) has **not** been compiled or run yet. [TEST_REPORT.md](TEST_REPORT.md) separates what was run from what was only written.

## What it does
- **Focus timer** by section (QA / VARC / DILR / General) with an optional goal. Notification controls (pause, resume, finish). A running session survives the app being swiped away, because elapsed time is derived from stored timestamps, not a ticking counter.
- **Today**: focus time against your daily target, one-tap Start, what is due for revision, tasks, the week, a countdown to an exam date *you* set.
- **Plan**: tasks (swipe to delete with Undo, repeat daily) and a 38-topic CAT syllabus with spaced revision at 1, 3, 7, 14 and 30 days.
- **Mocks**: score, percentile, section scores, mistake tags, trend, section comparison and a plain-language read-out. No predicted percentiles.
- **Stats**: 7/30/90 days, section balance, consistency heatmap, streaks.
- **Accounts (optional)**: email + password (with a verification email), Google sign-in, or no account at all. Cloud backup and sync across phones, account deletion, data export.
- **Privacy by design**: guest mode never touches the network; no ads, no analytics.

## Engineering highlights
| Problem | Approach |
|---|---|
| Sync without rewriting the app | SQL triggers record every change into an outbox table; a pure-Dart engine syncs it. Repositories are unaware. |
| Two phones, one student, offline edits | Pull first, last-writer-wins per record, deletions as tombstones, Undo-safe, idempotent apply, cursor on server time. |
| Sync running while data is wiped or deleted | Sync passes and account operations share one queue; a pass checks it still belongs to the signed-in owner. |
| Never lose a change made mid-upload | Outbox entries carry a revision; an entry is cleared only if it did not change while uploading. |
| Untrusted cloud data | Every record goes through the same parsers as backup import; bad records are skipped and counted. |
| Per-user isolation | One Firestore subtree per user and security rules that also validate document shape. |
| Timer that survives process death | Stored start/pause timestamps; elapsed time is computed, never counted. |
| Accessible, consistent UI | One palette with WCAG contrast ratios asserted in a test, 48 dp targets, shape + colour + label for subjects, 200 % text test. |
| Two UI bugs, root-caused | Persistent action snackbars and a `Center` expanding inside a `Wrap`; both fixed in shared code and covered by widget tests. |

Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · [docs/PORTFOLIO.md](docs/PORTFOLIO.md) · [DECISIONS.md](DECISIONS.md) · [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md)

## Tech stack
Flutter 3.50 / Dart 3.14 · `material_ui` · Riverpod 2 · sqflite (schema v3, versioned migrations) · SharedPreferences · flutter_local_notifications · Firebase Auth, Cloud Firestore, google_sign_in · bundled DM Sans + Barlow Condensed (SIL OFL) · GitHub Actions (analyze, test, SQL check, debug APK). No code generation.

## Run it
Guest mode, no setup:
```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```
With accounts and sync (about 20 minutes, free Spark plan, no card): follow [docs/FIREBASE_SETUP.md](docs/FIREBASE_SETUP.md), then
```powershell
flutter run --dart-define-from-file=firebase.json
flutter build apk --release --dart-define-from-file=firebase.json
```
Environment notes, the release APK and publishing to GitHub: [SETUP.md](SETUP.md).

## Repository map
```
lib/core        theme, shared widgets, database + migrations, cloud config
lib/features    sessions, timer, tasks, syllabus, mocks, stats, settings, backup, account, sync
test            unit, widget and sync-engine tests (in-memory fakes, no Firebase needed)
firebase        Firestore security rules
tool, tools     SQL verification script, Firebase config helper
docs            architecture, privacy policy, Firebase setup, portfolio kit
```

## Limits worth knowing
- Conflicts resolve by device clocks (a wrong clock can win).
- The running timer, theme and reminder time are per device.
- Email verification is offered, not enforced: sync works without it.
- No server functions (Spark plan): a second phone still signed in to a just-deleted account could upload leftover documents until its sign-in token expires (about an hour).
- "Delete all data" cannot reach a record that another phone created offline and never uploaded; it appears when that phone next syncs.
- "Delete all data" leaves empty deletion markers (record type and id, no content) in the cloud so other phones delete their copies. Deleting the account removes everything.
- The release APK is signed with the debug key unless you add `android/key.properties`: fine for your own devices and demos, not for a store.

_CAT OS is an independent tool and is not affiliated with the IIMs or the CAT conducting body._
