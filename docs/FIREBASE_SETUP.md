# Firebase setup and local testing: one sequence

About 20 minutes, once. Everything is on the free **Spark** plan: no credit card, no billing. If the console ever asks you to "upgrade to Blaze", **do not**; nothing in CAT OS needs it (no Cloud Functions, no Cloud Storage, no phone sign-in).

The app works without any of this (guest mode). Do this only when you want accounts and sync.

> Console labels below follow Firebase's documentation; Google renames buttons now and then. Where a label differs, pick the obvious equivalent.

## 1. Create the Firebase project
1. Open <https://console.firebase.google.com> → **Create a project** (or Add project). Name it e.g. `cat-os`. Turn **Google Analytics off** (not needed).
2. The project starts on **Spark (no-cost)**. Leave it there.

## 2. Register the Android app and add your signing fingerprint
1. Project overview → **Add app** → Android. Package name must be exactly: `com.suhailkhan.catos`. Skip the optional steps and the "download google-services.json" step for now.
2. Get the SHA-1 of your debug key (PowerShell; this is the JDK you already use):

   ```powershell
   & "C:\Program Files\Android\Android Studio1\jbr\bin\keytool.exe" -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android
   ```
   Copy the `SHA1:` line. (If the file does not exist, run `flutter build apk --debug` once.)
3. Project settings (gear) → **Your apps** → the Android app → **Add fingerprint** → paste the SHA-1.

   The release APK in step 8 is signed with this same debug key unless you create `android/key.properties`, so this one fingerprint covers both. If you later add your own release keystore, add its SHA-1 too.

## 3. Turn on sign-in
**Build → Authentication → Get started → Sign-in method**
- **Email/Password**: enable.
- **Google**: enable, choose a support email, save.

## 4. Create the database and publish the rules
1. **Build → Firestore Database → Create database.** Edition: **Standard**. Database ID: `(default)`. Location: pick one near you (for India, `asia-south1`); it cannot be changed later. Start in **production mode**.
2. Open the **Rules** tab, replace everything with the contents of `firebase/firestore.rules` from this project, and **Publish**.

## 5. Download the config and generate `firebase.json`
1. Project settings → Your apps → Android → **Download google-services.json**. Do this *after* steps 2 and 3 so the file contains the Google web client.
2. In the project folder (PowerShell):

   ```powershell
   .\tools\firebase_config.ps1 -GoogleServicesJson "$env:USERPROFILE\Downloads\google-services.json"
   ```
   This writes `firebase.json` (git-ignored). If it warns that no web client was found, redo step 3 then download the file again.

`google-services.json` itself is not used by the build and is git-ignored; delete it if you like.

## 6. Run with Firebase enabled

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
python tool/verify_sync_sql.py          # optional: checks the database triggers (needs Python)
flutter run -d <your-device-id> --dart-define-from-file=firebase.json
```
In VS Code, pick the launch configuration **CAT OS (with Firebase)**. Plain `flutter run` (or **CAT OS (guest only)**) runs without cloud features.

Install over the existing app, do not uninstall first, so the database upgrade from v2 to v3 is tested on your real data.

## 7. Test checklist (report only failures)
Settings → **Back up and sync**.

| # | Do this | Expect |
|---|---|---|
| 1 | Create account with an email + password (6+ chars) | Account screen shows your email and "Synced just now"; a verification email arrives (check Spam; the wording is editable under Authentication → Templates) |
| 2 | Open the Firebase console → Firestore → `users/<uid>/records` | One document per session/task/mock/topic you already had, plus `settings~app` |
| 3 | Add a task, wait about 30 seconds (or tap **Sync now**) | A new `tasks~…` document appears |
| 4 | Sign out, sign in with **Continue with Google** | Works; if the Google account is different you are asked to merge or replace |
| 5 | Second phone (or uninstall/reinstall): install, sign in with the same account | Onboarding is skipped, all data and your name/exam date appear |
| 6 | Turn on airplane mode on phone A, log a session, turn it off | Session appears on phone B within five minutes, or straight away when you reopen the app on B |
| 7 | Edit the same task title on both phones offline, reconnect both | The later edit wins on both |
| 8 | Swipe-delete a task on A → Undo within 6 s | Task stays; after sync it is not deleted on B |
| 9 | Delete a task on A (no Undo) | It disappears on B after B's next sync (reopen the app on B to force it) |
| 10 | Wrong password | A plain message ("Email or password is incorrect."), no crash |
| 11 | Account → **Export my data** | Share sheet with a JSON file |
| 12 | Settings → **Delete all data** (signed in) | Console shows every record with `del: true` and `p: null`; app returns to onboarding |
| 13 | Account → **Delete account and cloud data** | Account gone from Authentication → Users; app keeps its local data as a guest |
| 14 | Console → Firestore → Rules playground, simulate a read of `users/someone-else/records/x` as your user | Denied |

## 8. Build the release APK

```powershell
flutter build apk --release --dart-define-from-file=firebase.json
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
The APK is at `build\app\outputs\flutter-apk\app-release.apk`. Without `android/key.properties` it is signed with your debug key (fine for installing on your own devices and for sharing a demo; not for any store). Test the same checklist on it once: R8 shrinking can break things a debug build does not.

If the release build fails in R8 ("missing class … add -dontwarn"), send me the message, or as a last resort set `isMinifyEnabled = false` and `isShrinkResources = false` in `android/app/build.gradle.kts`.

## 9. Cost and quota safety
- **Spark cannot bill.** At the limit a service simply stops answering until the daily reset (midnight Pacific).
- Firestore free quota per day: 50,000 reads, 20,000 writes, 20,000 deletes; 1 GiB stored. One study record = one write per change, plus one read per phone that downloads it. A student's normal use is hundreds of operations a day.
- CAT OS checks for changes every five minutes while open (plus on open/close and when something changed), not continuously.
- Sources: Firebase pricing and Firestore quotas pages (checked 2026-12-02).

## Troubleshooting
| Message | Cause and fix |
|---|---|
| Google sign-in: "clientConfigurationError" / cancelled right after choosing an account | SHA-1 missing or wrong in step 2, or `GOOGLE_WEB_CLIENT_ID` empty in `firebase.json` (redo 3, then 5) |
| "This sign-in method is not enabled" | Step 3 not done |
| "The cloud refused access" | Rules not published (step 4.2) |
| "The cloud database is not ready" | Firestore database not created (step 4.1) |
| Account row says "not set up in this build" | You ran without `--dart-define-from-file=firebase.json` |
| "Sync problem" that does not go away | Tap Sync now; if it persists, send me the text under it |
