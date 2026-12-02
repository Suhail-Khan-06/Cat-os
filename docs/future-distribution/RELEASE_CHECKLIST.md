# Release checklist (optional)

> **Not needed for the portfolio.** CAT OS is not being published. Kept for the day you decide to distribute it. Note: the app now declares the INTERNET permission and collects account data when signed in, so the Data Safety answers below, written for the local-only app, must be redone first (see `docs/privacy-policy.md`).


Requirements below were checked against Google's current Play documentation while writing this; Google changes them, so re-check the Play Console "App content" and "Release" pages before submitting.

## Before the first upload
- [ ] `flutter analyze`, `flutter test`, `flutter build apk --debug` clean on v0.2.1+ (confirmed by you).
- [ ] A **release** build has been made and installed once (`flutter build apk --release`): R8 shrinking can break things that debug builds do not, so run the timer, notification buttons, backup export/import and reminders on the release APK.
- [ ] Manual device checklist in `TEST_REPORT.md` passed.
- [ ] **applicationId** final (`com.suhailkhan.catos`). Permanent after first upload.
- [ ] `pubspec.yaml` version bumped (`version: x.y.z+N`; N must increase every upload) and `kAppVersion` in `lib/core/constants.dart` matches.
- [ ] targetSdk/compileSdk 36 (set). 16 KB page-size: no bundled native libs besides Flutter/sqflite/plugins; confirm with a release build analysed in Android Studio (**Build -> Analyze APK**) (unverified).
- [ ] Release manifest: inspect merged manifest (`android/app/build/intermediates/merged_manifests/release/...` or `aapt dump permissions`). INTERNET is now declared (sign-in and sync only). (unverified)
- [ ] Release signed with your upload key (build guard enforces it).
- [ ] App icon, feature graphic (1024x500), 2–8 phone screenshots captured from the **release** build.

## Play Console
- [ ] Developer account (one-time fee). Personal accounts created after 2023-11-13 must run a **closed test with at least 12 testers opted in for 14 continuous days** before applying for production.
- [ ] Create app: name, default language, free, app (not game).
- [ ] Upload `.aab` to a **Closed testing** track; add testers by email list; share the opt-in link.
- [ ] Privacy policy URL (host `docs/privacy-policy.md`, e.g. GitHub Pages) and enter it under App content.
- [ ] Data safety form: see `docs/future-distribution/PLAY_STORE_LISTING.md` (as designed: no data collected, none shared).
- [ ] Content rating questionnaire (no violence/UGC/ads: expect "Everyone"); target audience: 18+ is the safest choice for an MBA-exam app; not designed for children.
- [ ] Ads: **No**. Government app / news / health / financial: **No**.
- [ ] Account deletion: not applicable (no accounts); in-app "Delete all data" exists.
- [ ] Store listing text from `docs/future-distribution/PLAY_STORE_LISTING.md`.
- [ ] After 14 days with 12 testers: apply for production access, answer the questionnaire honestly (describe tester feedback and changes made).

## After release
- [ ] Watch Android vitals / crash reports in Play Console (no third-party analytics are bundled).
- [ ] Keep the keystore and passwords backed up in a password manager.
