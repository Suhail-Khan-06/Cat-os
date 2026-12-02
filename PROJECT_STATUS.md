# Project status: CAT OS 0.5.0 (portfolio edition)

_Last updated: 2026-12-02. **Confirmed by you** = your own testing or output. **Written** = code exists but has not been compiled or run. I cannot run Flutter or Gradle here._

## Goal
A working portfolio app. Not being published; Play Console work is parked (`docs/future-distribution/`). Development ends with this round, once the checks in `TEST_REPORT.md` pass.

## Confirmed by you (fix1 build, Android emulator, your Firebase Spark project)
- Google Sign-In, login persistence, sign-out
- Email registration and login, incorrect-password handling
- Password reset email delivered
- Guest mode and local persistence
- Account switching and the replace flow
- Firestore document creation and deletion markers
- Offline-to-online synchronisation
- `flutter analyze`: no issues
- `flutter test`: 123 passed, 1 failed (ChoiceTag, 360 dp at 100 % text)

These results are from before the changes below, several of which touch the same code. Re-check them with the final sequence.

## Written since (automated checks passed 2026-12-03: `flutter analyze` clean, `flutter test` 138/138, SQL check 17/17; not yet tried on a device)
| Area | Change |
|---|---|
| Email verification | Was never sent. Now sent on registration, with resend, cooldown and "I've verified" |
| Sync safety | One queue for sync passes and sign-out, replace, account deletion, data deletion |
| Account deletion | Failure re-uploads the cloud copy; no false "deleted" message; another account's data is not re-assigned |
| Delete all data | Leaves deletion markers, so other phones delete instead of restoring |
| Restore | Cloud settings win when a phone is linked; imported and Undone records survive earlier deletions |
| Onboarding, ChoiceTag test | From fix2-partial; checked against the full source |

Details: `CHANGELOG.md`.

## Not verified by anyone
Account deletion, cloud restoration on a fresh install, sync between two devices, delivery of the verification email, Firestore rule denial of another user's data, release APK (R8), v2 to v3 database upgrade, a physical phone with 0.5.0.

## Before publishing the repository
- `docs/privacy-policy.md` still has `[date]`, `[your name]`, `[your email address]`.
- No screenshots yet.
