# Setup (Windows, PowerShell or CMD, VS Code, Motorola Edge 40 Neo)

Current version: **0.5.0 (portfolio edition: bug fixes + optional accounts and sync)**. Guest mode needs no extra setup; for accounts and sync follow `docs/FIREBASE_SETUP.md` (one sequence).

Your environment (from your `flutter doctor -v`): Flutter 3.50.1, Dart 3.14.0, Android SDK 36.0.0 with build-tools 36.0.0, JDK 21 (Android Studio's bundled JBR), licences accepted. That all satisfies this project (needs Flutter >= 3.50, JDK >= 17, SDK 36). No installs needed.

> I cannot run any of the commands below. If one fails, copy the **full** output.

## 1. After extracting the ZIP
Use a **fresh folder** (do not extract over the old one, stale Gradle files cause confusing errors). Open the folder that contains `pubspec.yaml`, then run:

```powershell
flutter clean
flutter pub get
flutter analyze
flutter test
```

Expected: `pub get` OK; `analyze` -> "No issues found!"; `test` -> "All tests passed!" (138 test cases by source count).

> **Keep your data when upgrading.** To test the database upgrade (v2 to v3: adds the sync outbox), do **not** uninstall the app from your phone first: `flutter run` installs over the top and keeps your existing data.

## 2. Phone
Settings -> About phone -> tap Build number 7 times -> System -> Developer options -> **USB debugging** on. Plug in, choose **File transfer** USB mode, accept the "Allow USB debugging" prompt.

```powershell
flutter devices
```
Your phone should be listed (note its id).

## 3. Build and run

```powershell
flutter build apk --debug
flutter run -d <your-device-id>
```

The first build downloads Gradle 9.5.0 (~200 MB) and Android Gradle Plugin 9.3.1 and can take 5-10 minutes. Later builds are fast.

If Windows asks about Gradle network access, allow it. If the build prints warnings that some plugins "apply the Kotlin Gradle Plugin", that is expected (see DECISIONS D20) and not an error.

## 4. Screenshots for the visual review
The redesign has not been seen on a screen yet. Capture the screenshots listed in `DESIGN_SYSTEM.md` section 13 (dark and light, plus one at the largest font size) and send them in one batch. On the phone: power + volume-down.

## 5. If something fails, send me
- `flutter analyze` output (if any issues), or
- `flutter test` output (the failing test names and messages), or
- `flutter build apk --debug -v` output (the part starting at "FAILURE:" and "What went wrong:").

## 5b. Accounts and sync (optional)
Everything about Firebase, the release APK and the two-phone test is in `docs/FIREBASE_SETUP.md`. Plain `flutter run` (no defines) gives guest mode only.

## 6. Troubleshooting
- **"Gradle version ... lower than Flutter's minimum"**: you are building an old copy. Use the v0.2.1 folder; check `android/gradle/wrapper/gradle-wrapper.properties` says `gradle-9.5.0-all.zip`.
- **Java errors**: run `flutter config --jdk-dir="C:\Program Files\Android\Android Studio1\jbr"` (the path your `flutter doctor` printed).
- **Out of memory in Gradle**: change `-Xmx4G` in `android/gradle.properties` to `-Xmx6G` (needs enough RAM).
- **Phone not listed**: another USB cable/port; `adb devices` must show "device", not "unauthorized".
- **Notifications missing (Android 13+)**: allow notifications for CAT OS in system settings; the app asks when you start a session or enable the reminder.

## 7. Release APK

```powershell
flutter build apk --release --dart-define-from-file=firebase.json
adb install -r build\app\outputs\flutter-apk\app-release.apk
```
Output: `build\app\outputs\flutter-apk\app-release.apk`. Without `--dart-define-from-file` you get a guest-only app.

Without `android/key.properties` the APK is signed with your debug key, whose SHA-1 is already registered in Firebase. To use your own key instead:

```powershell
keytool -genkey -v -keystore $env:USERPROFILE\catos-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
Copy-Item android\key.properties.example android\key.properties
# edit android\key.properties: storeFile, storePassword, keyAlias=upload, keyPassword
```
Then add that key's SHA-1 in Firebase (Project settings → Your apps), or Google sign-in will fail. Installing over a build signed with a different key requires uninstalling first (export your data before you do). Keep the keystore and passwords out of the repository.

If R8 fails or the release app crashes where debug did not, set `isMinifyEnabled = false` and `isShrinkResources = false` in `android/app/build.gradle.kts` and rebuild.

## 8. Publish to GitHub safely

Run in the project folder, after `flutter pub get` (commit the `pubspec.lock` it creates). Fill the placeholders in `docs/privacy-policy.md` first.

```powershell
git init -b main
git add .
git status
git ls-files | Select-String "firebase.json|google-services|key.properties|\.jks|\.keystore"
git grep -n "AIza"
```
Before committing, check:
- the `Select-String` line prints only `android/key.properties.example`;
- `git grep` prints nothing;
- `git status` lists no ZIP, APK or backup/export JSON files you did not mean to publish.

Then create an **empty** repository on github.com (no README, no licence) and:

```powershell
git commit -m "CAT OS 0.5.0"
git remote add origin https://github.com/<your-username>/cat-os.git
git push -u origin main
```
`firebase.json`, `google-services.json`, `key.properties` and keystores are git-ignored. Never use `git add -f` on them. The workflow in `.github/workflows/ci.yml` runs on the push and builds without any Firebase values. If a secret is ever committed, deleting the file is not enough: it stays in history, so remove the repository and start again, and replace the key.
