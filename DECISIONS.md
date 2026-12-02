# Decisions

Each entry: decision, why, what it costs. Newest assumptions are flagged **(unverified)** where I could not test them.

**D1 – Rebuild the app layer instead of patching.** The old code had ~13k lines, codegen, a 1,400-line timer screen, and three overlapping notification services. Patching would have kept the debt. Cost: lost old dev data (no users).

**D2 – Remove Gemini/AI entirely.** Needs a user key, internet, a free tier that is not guaranteed, and a data-sharing disclosure; value over deterministic insights was low. Re-adding later is easy behind an interface if ever wanted, but it must never be required.

**D3 – Isar -> sqflite.** Isar is unmaintained and ships native libs (Play's 16 KB page-size requirement). sqflite needs no codegen and has simple versioned migrations. Cost: hand-written SQL.

**D4 – Local-only v1, Firebase sync deferred (superseded by D34-D44; implemented in 0.5.0).** "Zero recurring cost" and "no secrets" are easiest to guarantee with no backend. The schema already uses uuid primary keys and `updated_at`, so sync is additive. Firebase's free tier would be fine, but it needs a Google account/project setup from the user and adds a privacy-policy and Data Safety burden.

**D5 – One optional, inexact daily reminder.** `inexactAllowWhileIdle`, rolling 14-day window re-planned at every launch and when settings/progress change; skipped when the day's target is met. No exact alarms (Play restricts `USE_EXACT_ALARM` to alarm/calendar apps). Cost: may fire a few minutes late; if the app is not opened for 14 days reminders stop.

**D6 – Permissions minimised** to `RECEIVE_BOOT_COMPLETED` (reschedule after reboot) and `POST_NOTIFICATIONS` (runtime, in context). INTERNET was added in 0.5.0 for optional sign-in and sync (D34). **(unverified: confirm the merged release manifest).**

**D7 – No hard-coded exam date.** User sets it (onboarding/Settings), stored as `yyyy-MM-dd`. A passed date shows a "set next date" state. Works for CAT 2027 and later.

**D8 – Streak = days with >= 10 min focus; no freezes.** Simple, explainable, testable. Today not yet studied does not break yesterday's streak.

**D9 – Sessions are immutable records.** Duration cannot be edited after saving (only the note); a wrong session is deleted (Undo available) and re-logged. Keeps stats trustworthy. Trim happens *before* saving.

**D10 – Wall-clock timer.** Elapsed = banked + (now - segmentStart), persisted as one JSON preference. Survives process death; clock moved backwards never yields negative time; save is idempotent via session id.

**D11 – Midnight splitting.** A session over midnight credits each day proportionally (sums exactly). Day arithmetic uses `addDays`/`daysBetween`, never `Duration(days:)` (DST-safe).

**D12 – Riverpod 2.x, no codegen; plain `Notifier`s.** Fewer moving parts; code uses only APIs that also exist in 3.x.

**D13 – applicationId `com.suhailkhan.catos`.** Replaces `com.example.*`, which Play does not accept. **Permanent after first upload** — change it before then if you prefer another (it appears in `build.gradle.kts` and the Kotlin package path).

**D14 – Backup import is a merge.** Match by id; overwrite only if the file's `updated_at` is newer; one transaction; whole file validated first; invalid rows skipped and counted; settings only fill empty fields. Importing the same file twice changes nothing.

**D15 – Bundled DM Sans; custom-painted charts.** No runtime network, small, fully testable layout.

**D16 – targetSdk/compileSdk 36.** Google's current requirement for new apps/updates (the 2026-08-31 deadline has passed). Flutter 3.50's `flutter.compileSdkVersion`/`targetSdkVersion` are also 36. *(Superseded in part by D20 for AGP/Gradle versions.)*

**D17 – Signing.** Release uses `android/key.properties` (git-ignored); a Gradle guard fails `bundleRelease` without it so a debug-signed bundle can never be uploaded. Use Play App Signing; keep the upload keystore backed up outside the repo.

**D18 – Privacy stance: "no data collected".** Everything on-device; export only via user-initiated share sheet. Privacy policy still required by Play and provided in `docs/privacy-policy.md`.

**D19 – Migrate to `material_ui` now; do not upgrade other dependencies.** Flutter 3.50 deprecates `package:flutter/material.dart`; it still works, but the user asked for zero avoidable warnings and the migration is mechanical for an app that uses no `flutter_localizations`/Cupertino and has no dependency exposing Material types. `material_ui` changelog 1.0–1.12 lists no breaking changes. `pub get` lists 17 packages with newer versions outside our constraints (several transitive; the direct ones include Riverpod 3, share_plus 13, file_picker 13, flutter_local_notifications 23). None is required by any error seen so far, and the major bumps change APIs that need code changes and re-verification, so they are deferred and tracked, not applied blindly.

**D20 – Android toolchain follows Flutter 3.50's template exactly.** Gradle 9.5.0, AGP 9.3.1, Kotlin 2.4.20, JVM target 17, `android.newDsl=false`, `android.builtInKotlin=false`. Flutter 3.50 hard-fails below Gradle 9.3.1 / AGP 9.1.1 / Kotlin 2.4.10. The flags are the template's way to let plugins that still apply the Kotlin Gradle plugin keep building; they are deprecated in AGP 10, to be removed when plugins migrate. The app module declares no Kotlin plugin (Flutter's Gradle plugin applies it), like the template. Your JDK 21 (Android Studio JBR) satisfies Java >= 17.

**D21 – Widget smoke tests use fake repositories, not a SQLite FFI backend.** Avoids adding a native-test dependency and keeps tests fast. The real SQL is therefore still only exercised on-device.

**D22 – Do not upgrade `file_picker` / `share_plus` yet.** The Flutter 3.50 build warns that both apply the Kotlin Gradle Plugin; it says future Flutter versions may fail, not that this one does (your debug build and run succeeded). Their changelogs: file_picker 11.0.0 added AGP 9 support and removed its own KGP in 12.0.0-beta.4, but 12.0.0 changed `pickFiles()` to return `List<PlatformFile>`, defaults `allowMultiple` to true, and 13.0.0 removed `withData`; share_plus 11.0.0 introduced `SharePlus.instance.share(...)` and deprecated `Share`, and 13.3.1 applies KGP unless built-in Kotlin is enabled (we keep it disabled per D20). Cost/benefit now: two API migrations in the backup path, unverifiable by me, for a warning that might remain. Revisit when we enable `android.builtInKotlin=true`, or when a Flutter release actually fails; both packages are used only in Settings -> Export/Import.

**D23 – Syllabus = fixed catalog + per-topic progress row.** Topic ids are stable strings stored in the DB and backups (never rename). Progress is a single row per topic (`id` = topic id), which makes backup merges idempotent. No per-topic notes, confidence ratings or custom topics yet: keep the first version small and let real use show what is missing.

**D24 – Fixed revision intervals 1/3/7/14/30 days; two outcomes only.** A classic, explainable schedule. "Good" advances, "Needs more work" restarts; no SM-2 ease factors, which need more inputs than a student will give daily. Revision is a to-do shown on Today, not a push notification, to avoid adding notification load (D5).

**D25 – Database migration v2 is additive.** Never alters or drops v1 tables, so upgrading a phone that already has v0.2.x data preserves it. The migration itself runs only on a device; it has no automated test (no SQLite backend in tests, D21), so the first upgrade on your phone is its real test.

**D26 – Visual direction "Instrument" over "Study notebook".** Both were considered. The app is mostly numbers read at a glance, often at night; Instrument (charcoal, condensed numerals, one signal colour) serves that and matches the brief's Matiks-style confidence without copying its colours, layout or game language. The notebook direction is closest to the generic cream-and-serif look and weak in dark mode. Identity: a highlighter on a dark desk, plus a ruler of ticks. Cost: a bolder look that only real screenshots can validate.

**D27 – Add Barlow Condensed (SIL OFL 1.1, bundled).** DM Sans has no `tnum` feature, so the old tabular-figures request did nothing and the timer jittered. Barlow Condensed has it, is condensed (the brief's "confident display typography"), and costs about 330 KB for three weights. DM Sans stays for reading text. Both licences are shown on the in-app licences page. Condensed type is never used below 20 sp.

**D28 – Navigation: Tasks and Syllabus merge into a Plan tab; Start moves onto Today.** "Open the app and start studying" was 3 taps; it is now 1 (Start uses the remembered subject and goal; the timer can be discarded if tapped by mistake). Revision is on Today and one tap from the bar, instead of buried behind a card. Cost: the Tasks tab was renamed and `SyllabusScreen` no longer exists as a route.

**D29 – No cards; rows and hairlines.** Hierarchy comes from type, space and alignment. `AppCard` was deleted rather than kept "just in case". Checkboxes are squares with 48 dp targets; selection uses outline weight and bold text, not colour alone.

**D30 – Light mode inverts the primary action.** A yellow fill on a pale page has about 1.2:1 contrast against the background, so in light mode the primary is ink with a yellow label (13:1). Dark mode keeps yellow with an ink label. Data marks in light mode use a darker gold (4.75:1).

**D31 – Subject identity = colour + shape + label.** QA square, VARC triangle, DILR diamond, General circle, always beside the text name. Satisfies "not colour alone" without extra badges.

**D32 – Running timer is a mini strip above the nav bar.** Reachable with the thumb, offers pause/resume without leaving the screen, and removes the status-bar padding workaround the top banner needed.

**D33 – Backend readiness is by slot, not by stub.** The design system documents where Account, sync status, sign-in and guest mode go (a Settings group, one text status line, existing form components). No cloud UI is shown because nothing is implemented; showing it would be misleading. The offline-first architecture already matches the plan (SQLite is the source of truth, `updated_at` merge exists for backup). Firebase Spark limits, Google Sign-In setup and the Data Safety impact still have to be verified in the backend milestone: **not verified yet**.

## v0.5.0 (portfolio edition, backend)

**D34 – Direction change: portfolio app, not a Play release.** The goal is a complete, demonstrable product that wins freelance work. Play Console steps, store listing, closed testing and the icon source files were dropped from the active path (docs moved to `docs/future-distribution/`). INTERNET permission is now declared because sign-in and sync need it; guest mode never uses the network.

**D35 – Firebase Spark, no Functions, no Storage.** Auth + Firestore only, which are available without billing (Firestore free quota: 1 GiB, 50k reads, 20k writes, 20k deletes per day; checked 2026-12-02). Spark cannot be charged: past the quota the service stops until the daily reset. Cost: no server-side logic, so all conflict handling is on the client.

**D36 – SQLite stays the source of truth; sync observes the database.** Triggers write an outbox row per change, so no repository was rewritten and offline behaviour is unchanged. Cost: schema v3 migration (additive, existing rows seeded into the outbox) and SQL that had to be verified; this part was run for real in Python's SQLite (`tool/verify_sync_sql.py`, 17 checks).

**D37 – Last-writer-wins per record by `updated_at`, deletes as tombstones.** Simple, explainable, good enough for one person on two phones. A pending local delete beats an older remote edit. Cost: depends on device clocks (a wrong clock can win). Field-level merge was rejected as over-engineering.

**D38 – Pull first, then push; cursor on a server timestamp with `>=`.** Pushing first would let a stale phone overwrite newer cloud data. The cursor uses Firestore's server time (not the client clock) so a re-uploaded record (Undo) is still seen by other devices; `>=` plus idempotent apply avoids missing records written in the same instant.

**D39 – One document per record, `users/{uid}/records/{table~id}`.** Per-user isolation is one rule (`request.auth.uid == uid`). Cost: one write per changed record; fine within the free quota for a single student.

**D40 – Validate cloud data with the same parsers as backup import.** A malformed or hostile record is skipped and counted, never written to SQLite.

**D41 – Device remembers its owner account.** Signing in as a different account asks merge or replace; nothing syncs until chosen. Prevents silently mixing two people's data on one phone.

**D42 – Guest mode is "no account", not a separate code path.** The outbox simply fills with nothing consuming it; creating an account later queues everything for upload.

**D43 – Settings sync as one record; theme, reminder and running timer stay per device.** A reminder time or theme is a property of the phone, not the person.

**D44 – Firebase settings come from `--dart-define-from-file`, not `google-services.json` plugins.** No Gradle plugin, no key files in the repo, build still works without them. These values identify the project and are not secrets (access is governed by rules and by the Android package + SHA-1 restriction); `firebase.json` is still git-ignored. Cost: the Google web client id has to be copied (done by `tools/firebase_config.ps1`).

**D45 – Firestore client persistence disabled; own outbox with 25 s timeouts.** Firestore's offline queue never fails a write, which hides "offline" from the UI and can pile up hidden writes. SQLite is already the offline store, so the client treats a timeout as offline and retries.

**D46 – Release APK signs with the debug key unless `android/key.properties` exists.** Enough for installing on your own devices and sharing a demo; unsuitable for any store. Register the debug SHA-1 in Firebase for Google sign-in (one fingerprint covers both builds).

**D47 – Removed `flutter_launcher_icons` and `assets/icon/`.** The generated launcher icons are already in the Android resources; the generator was only needed once.
