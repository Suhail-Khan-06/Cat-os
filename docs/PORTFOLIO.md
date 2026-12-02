# CAT OS: portfolio kit

Everything here is for you to adapt on your own site. **Claims policy:** only things that are true of the code or that you have verified yourself. Items marked **[after you run it]** become usable once you have done the on-device pass; do not publish them before. Nothing here mentions users, downloads, ratings, performance gains or deployment, because none exist.

Facts you can state today (counted from the source, 2026-12-02):
- About 11,300 lines of Dart in 67 files under `lib/`, about 2,600 lines in `test/`, 138 test cases by source count.
- Five SQLite tables plus a change-tracking outbox, three versioned schema migrations.
- 38 syllabus topics; five revision intervals.
- Firebase free plan; no paid services.

Verified by hand on an Android emulator with a real Firebase Spark project (fix1 build, before the final changes): Google and email sign-in, login persistence, password reset email, guest mode, account switching, Firestore documents and deletion markers, offline-to-online sync. Analyzer clean and 123 of 124 tests passing on that build. Replace these with your final results after the sequence in `TEST_REPORT.md`.

## 1. Project description (short)
CAT OS is an Android study app for people preparing for the CAT MBA entrance exam. It replaces a mix of timers, notes and spreadsheets with one offline-first tool: a focus timer, daily tasks, a syllabus with spaced revision, a mock-test tracker and honest statistics. An optional account backs the data up and keeps two phones in sync.

## 2. Feature summary
- Focus timer by section, with notification controls and crash-safe sessions
- One-tap "Start" on the home screen using your last subject and goal
- Tasks with swipe-delete + Undo and daily repeats
- 38-topic syllabus with revision at 1, 3, 7, 14 and 30 days
- Mock tracker: score, percentile, section scores, mistake tags, trend, plain-language read-out
- Stats: 7/30/90 days, section balance, consistency heatmap, streaks
- Email (with verification), Google or no account; cloud backup and cross-device sync; export and delete your data
- Light and dark themes, large-text and screen-reader support

## 3. Architecture and stack
See `docs/architecture.png` (editable: `architecture.svg`) and `docs/ARCHITECTURE.md`.

```mermaid
flowchart LR
  UI[Screens] --> N[Riverpod notifiers]
  N --> R[Repositories]
  R --> DB[(SQLite)]
  DB -- triggers --> O[(Outbox)]
  O --> S[Sync engine]
  S <--> F[(Firestore: users/uid/records)]
  A[Firebase Auth] --> S
```

Stack: Flutter 3.50, Dart 3.14, Riverpod, sqflite, SharedPreferences, flutter_local_notifications, Firebase Auth + Firestore (Spark plan), GitHub Actions.

## 4. Engineering challenges and solutions
1. **Adding sync to an app that was already offline-only.** Rewriting every repository to talk to a server would have risked the working app. Instead SQL triggers record each change into an outbox; the sync engine is separate, pure Dart and unit-tested with in-memory fakes. The trigger logic was run against real SQLite (17 checks).
2. **Conflicts between two phones.** Last-writer-wins per record using each record's own timestamp, deletions kept as tombstones, a pending local delete beating an older remote edit, and Undo handled so a restored task is not deleted by another device. Tests cover two-device edit and delete orderings.
3. **Not losing edits made during an upload.** Outbox entries have a revision; clearing succeeds only if it is unchanged.
4. **Missing records in a time-based pull.** The pull cursor uses Firestore's server time and `>=`, with idempotent apply, so a re-uploaded old record (Undo) is still fetched and nothing in the same instant is skipped.
5. **Protecting the local database from bad cloud data.** Cloud records are validated with the same parsers as backup import; corrupt ones are skipped.
6. **Two users on one phone.** The phone remembers its owner account and asks merge or replace when another account signs in.
7. **Zero cost.** Spark plan only; polling is limited to a change check every five minutes plus on open/close and after edits; Firestore's own offline queue is disabled in favour of the app's outbox so offline state is visible.
8. **Account operations racing with sync.** A background pass could run while data was being wiped or deleted. Sync passes and account operations now go through one queue, a failed account deletion re-uploads the cloud copy, and "delete all" writes deletion markers so another device cannot bring the data back.
9. **Two real UI bugs.** A snackbar that never went away (framework default: persistent when it has an action) and selectors stacking vertically (a `Center` expands to full width inside a `Wrap`). Both were fixed once in shared code, with widget tests.
10. **Accessibility as data.** The palette's contrast ratios are asserted by a test; subjects use shape + colour + label; custom controls expose tap actions to TalkBack.

## 5. Recommended screenshots (take on the phone, dark and light where noted)
1. Today: with a running timer strip visible (dark)
2. Focus: subject and duration selectors in one row each, timer running (dark)
3. Plan, Syllabus view showing the revision ladder and due topics (dark)
4. Mocks: latest score, trend and section comparison (dark)
5. Stats: 30-day chart and consistency heatmap (dark)
6. Today in light theme
7. Account screen, signed in, "Synced just now"
8. Two phones side by side showing the same data after a sync **[after you run it]**
9. Firebase console: `users/<uid>/records` documents with no personal content visible (blur the uid)
10. Largest text size on Today

## 6. Demo video script (about 75 seconds)
| Time | Show | Say (suggested) |
|---|---|---|
| 0-8 | Today screen | "CAT OS is an offline-first study planner I built in Flutter for CAT aspirants." |
| 8-20 | Tap Start, timer runs, lock screen notification, pause from it | "One tap starts a session. It keeps running in the notification and survives the app being closed." |
| 20-30 | Finish session, summary sheet | "Sessions are logged by subject, with a note." |
| 30-42 | Plan: syllabus, mark a topic studied; Today shows it due later | "Studied topics come back for revision at fixed intervals." |
| 42-52 | Mocks: add a mock, show trend and read-out | "Mock scores become a trend and plain-language insights, with no made-up predictions." |
| 52-68 | Phone A add a task, phone B shows it; delete with Undo | "Sign in and the same data appears on a second phone. Everything works offline first; sync catches up." |
| 68-75 | Account screen, guest option, architecture image | "No account is required. Sync uses Firebase's free plan and per-user security rules." |

Record only after the on-device pass; do not show features you have not seen working.

## 7. GitHub README
`README.md` in the project root. Add the screenshots from section 5 under the title once taken, and update the status note with the results of your final run. Publishing steps: `SETUP.md`.

## 8. Résumé description
**CAT OS: Flutter study planner with offline-first cloud sync** (personal project)
- Built an Android app in Flutter/Dart (Riverpod, SQLite) with a focus timer, spaced-revision syllabus, mock-test analytics and statistics.
- Designed an offline-first sync layer on Firebase (Auth, Firestore, free plan): SQL-trigger change outbox, last-writer-wins with tombstones, idempotent pull/push, per-user security rules.
- Wrote a pure-Dart sync engine with in-memory fakes and tests for conflict, account-switching and deletion scenarios; verified the database triggers in SQLite (17 checks).
- Root-caused and fixed UI bugs in shared components; built an accessible design system with test-enforced contrast ratios.

(Add a line such as "Tests: N passing" only with the numbers from your own `flutter test` run.)

## 9. Client-facing capabilities
I build mobile apps that keep working without a connection and sync when one is available. For a product like CAT OS that means: your data lives on the phone first, so the app is fast and never blocked by a bad network; an optional account then keeps devices in step, resolves conflicts predictably and keeps each user's data isolated. I can add sign-in (email, Google), cloud backup, data export and account deletion, design a consistent accessible interface, and set up automated checks (analysis, tests, build). I keep infrastructure on free tiers where that is enough and tell you plainly what has been tested and what has not.

## 10. Verifiable achievements, and what is not claimed
True now: a documented architecture; a sync design with tests written for the conflict cases; trigger SQL verified in SQLite; root-cause analyses (snackbar, selector layout, missing verification email); a design system with computed contrast ratios; CI configuration; the emulator checks listed at the top.
**[after you run it]:** final build analyzer clean and tests passing (give your own counts), verification email, account deletion and restore working, release APK, two-phone sync, TalkBack pass.
Not claimed, because it is not true: any users, installs, ratings, store presence, performance numbers or load testing.
