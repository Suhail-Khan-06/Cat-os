# CAT OS: Privacy Policy

_Effective: [date]_

CAT OS ("the app") is a study planner and focus timer for CAT aspirants, published by [your name]. It is a portfolio project and is not distributed through an app store at this time.

## Summary
- **Guest mode (default):** everything you enter stays on your device. Nothing is sent anywhere.
- **With an account (optional):** the same data is copied to a private area of Google Firebase so you can back it up and open it on another phone. Only your own account can read or write it.
- No ads, no analytics, no tracking. Data is never sold or shared.

## What the app stores
- Study sessions (subject, start/end time, duration, optional note)
- Tasks you create, and repeating tasks
- Mock-test scores, tags and notes you enter
- Which syllabus topics you have studied and when revisions are due
- Settings: name (optional), CAT exam date, daily target (reminder time and theme stay on the device)

## If you create an account
- **Sign-in data:** your email address (email sign-in) or your Google account's email and name (Google sign-in) are handled by Firebase Authentication. Passwords are never visible to the app's developer. Email accounts are sent a verification link by Firebase.
- **Cloud copy:** your sessions, tasks, mocks, syllabus progress and the synced settings above are stored in Cloud Firestore under your account's ID. Security rules allow only you to read or write them.
- **Provider:** Google LLC (Firebase). Data is stored in the region chosen for the Firebase project.
- **Offline first:** the app always works from the copy on your phone; the cloud copy is updated in the background when you are online.
- If you edit the same item on two phones, the most recent edit is kept.

## What the app does not do
- No analytics, advertising or tracking
- No access to contacts, location, camera or microphone
- No access to files except those you choose through the system file picker or share sheet

## Permissions
- **Notifications:** the running-timer notification and the optional daily reminder.
- **Receive boot completed:** so the reminder is rescheduled after a restart.
- **Internet:** only used for sign-in and sync. Guest mode never uses the network.

## Export and backup
"Export" creates a JSON file only when you ask and hands it to the Android share sheet; you choose where it goes. "Import" reads only a file you pick. Android's system backup may include the app's local data in your Google backup if enabled in your device settings.

## Deleting your data
- **Settings → Delete all data:** removes everything from this phone and, if you are signed in, empties your cloud records (your sign-in account itself stays). Empty deletion markers (record type, ID and time, no content) remain so that your other phones delete their copies; deleting the account removes these too. If the phone holds a different account's data, only the phone is cleared and you are signed out.
- **Account → Delete account and cloud data:** permanently deletes your account and its cloud data. Data on the phone stays and keeps working as a guest.
- Uninstalling the app removes the data on the phone.

## Children
The app is intended for adults preparing for the CAT exam and is not directed to children.

## Changes
If this policy changes, the updated version will be published at this address with a new date.

## Contact
[your email address]
