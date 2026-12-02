# Architecture

Offline-first Flutter app. SQLite is the source of truth; an optional Firebase account adds backup and cross-device sync. No code generation.

![Architecture](architecture.png)

(Editable vector version: `architecture.svg`.)

```
lib/
  main.dart            open prefs + SQLite, ProviderContainer, then init notifications
  app.dart             MaterialApp; onboarding vs shell; watches reminderSyncProvider
  core/
    constants.dart     limits, CatSubject enum
    time/day_utils     calendar-day maths (DST-safe), midnight splitting
    db/app_database    sqflite open + versioned migrations (v1 tables, v2 syllabus, v3 change tracking)
    cloud/             FirebaseConfig (build-time settings; no secrets in the repo)
    providers          prefs, db, todayProvider (rolls over at midnight / on resume)
    notifications/     NotificationService (timer + reminders), best-effort
    theme/             AppPalette (semantic tokens), AppTheme, numberStyle
    widgets/           common (rows, slab, metrics, empty/error), controls (tags, segments, ruler, checkbox), charts
  features/
    timer/             ActiveSession (pure), TimerNotifier, Focus screen
    sessions/          SessionRecord, repository, provider, history screen
    stats/             StudyStats (pure) + provider + Stats screen
    tasks/             TaskItem/RecurringTask, repository, provider, screen
    mocks/             MockTest, MockInsights (pure), repository, screens
    syllabus/          fixed topic catalog, TopicProgress (pure revision schedule), repository, provider, syllabus view + revision ladder
    settings/          AppSettings (SharedPreferences), reminder sync, screens
    backup/            BackupCodec (pure JSON), BackupService (transactional merge)
    plan/              Plan tab = Tasks view + Syllabus view
    account/           AuthService interface, Firebase auth + Firestore adapters, Account screen
    sync/              outbox schema (triggers), SyncEngine, remote applier, SyncController
    dashboard/ shell/ onboarding/   (shell: flat nav bar + mini timer strip)
```

## Principles
- **Pure logic is separate from Flutter** (`ActiveSession`, `StudyStats`, `MockInsights`, `BackupCodec`, `day_utils`) so it is unit-testable.
- **One source of truth.** Stats and insights are derived from stored rows on demand; nothing aggregate is persisted.
- **Calendar days are `yyyy-MM-dd` strings** (tasks) or computed from local timestamps (sessions); no `Duration(days:)` arithmetic.
- **Timer = timestamps, not ticks.** State is one JSON preference; the UI ticks a stream aligned to second boundaries.
- **Sync by construction.** Every table: text primary key, `created_at`, `updated_at` (epoch ms). Backup import and cloud sync both resolve conflicts by `updated_at`.
- **Failure containment.** Notification errors are caught and logged; they never break the timer or UI. A corrupt persisted timer is discarded, not crashed on.

## Data
SQLite file `cat_os.db`: `study_sessions`, `tasks` (unique partial index on `(recurring_id, day)`), `recurring_tasks`, `mock_tests`, and (schema v2) `topic_progress`. Settings and the active timer live in SharedPreferences. Migrations are a numbered map in `app_database.dart`; add the next `_vN` and bump `_schemaVersion` for schema changes; never edit an existing step.

## State
Riverpod 2.x `Notifier`/`AsyncNotifier`. `statsProvider` derives from `sessionsProvider` and `todayProvider`. `reminderSyncProvider` re-plans reminders when settings, progress or the day change.

## Cloud sync (optional)
**Why it looks like this.** The app already had repositories writing straight to SQLite and a UI that reads from it. Instead of rewriting every repository to talk to a server, sync observes the database:

1. **Change tracking (schema v3).** Three triggers per table write one row into `sync_outbox(tbl, id, op, ts, rev)` on every insert, update or delete. Repeated edits of one record collapse into one entry; a delete followed by Undo collapses into a single "changed" entry. No repository code knows sync exists. `sync_meta.applying` switches the triggers off while pulled data is being written so it is not echoed back.
2. **Engine (`SyncEngine`, pure Dart).** Pull, apply with last-writer-wins by each record's own `updated_at`, then push what is still queued. Deletions travel as tombstones with the deletion time. A pending local deletion beats an older remote edit and loses to a newer one. Applying is idempotent and the pull cursor only advances after a successful apply, so any failure just retries. An outbox entry is cleared only if its `rev` is unchanged, so an edit made during an upload is never lost.
3. **Cloud model.** One Firestore document per record: `users/{uid}/records/{table~id}` with `t, id, u (updatedAt), del, p (row), s (server timestamp)`. The cursor is the server timestamp `s`, not the client clock, so a record re-uploaded with an old `u` (Undo) is still fetched by other devices. Security rules (`firebase/firestore.rules`) limit access to the owner and validate the document shape.
4. **Validation.** Every cloud record passes through the same model parsers as backup import. A malformed record is skipped and counted, never written.
5. **Account safety.** The device remembers which account its data belongs to (`sync.owner_uid`). Signing in as a different account asks whether to merge or replace; nothing syncs until the person chooses. First sign-in queues all existing local data and merges it with the cloud copy by the same rules.
6. **Guest mode** is simply "no account": the same code paths with the outbox filling up and nothing consuming it.

**Account safety.** `SyncController` runs sync passes and account operations (sign-out, replace, account and data deletion) through one queue. A pass runs only when the signed-in user is the recorded owner of the local data.

**Settings** (name, daily target, exam date, onboarded flag) sync as one record `settings~app`. Theme and reminder stay per device. The running timer is not synced.

**Limits.** Last-writer-wins by device clocks (a phone with a wrong clock can win conflicts). Recurring-task instances use deterministic ids (`{templateId}:{day}`) so two phones do not create duplicates. Firestore offline writes never fail, they wait, so the client treats a 25 s timeout as "offline" and retries; the free quota is 20k writes / 50k reads per day.
