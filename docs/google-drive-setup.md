# Google Drive backup: one-time setup

Backup to a file works with no setup. **Google Drive backup needs an OAuth client
that only you can create** (it is tied to your Google account and to the app's
signing key). Without it the Backup screen shows "Not set up in this build".

What the app asks for: for backup, the single scope `drive.appdata` (sign-in
also asks for the basic profile and, on its own screen, birthday and gender). Backups go to a hidden
per-app folder in the user's Drive. The app cannot see any other Drive file, and
the files do not appear in the Drive UI.

You need **two** OAuth clients in one Google Cloud project:

| Client | Used for | Where it goes |
|---|---|---|
| **Android** (package name + SHA-1) | Lets Google recognise this app | Nowhere in the code. Google matches it by package + SHA-1 |
| **Web application** | Its client ID is the `serverClientId` the Android sign-in library requires | `--dart-define=GOOGLE_SERVER_CLIENT_ID=...` |

## 1. Project and API

1. https://console.cloud.google.com/ : create a project (e.g. "Planner").
2. **APIs & Services > Library**: enable **Google Drive API** and
   **Google People API** (date of birth and gender at sign-in; without it they
   stay empty and sign-in still works).

## 2. Consent screen

1. **APIs & Services > OAuth consent screen** (Google Auth Platform > Branding / Audience).
2. User type **External**. Fill app name, support email.
3. Add scope `.../auth/drive.appdata`. At the time of writing Google lists this
   scope as non-sensitive; check what the console says for your project.
   Also add `.../auth/user.birthday.read` and `.../auth/user.gender.read`. If
   the console marks them sensitive, publishing the app needs Google's
   verification; until then people see an "unverified app" warning.
4. While the app is in **Testing**, only accounts you list under **Test users**
   can sign in. Add your own Google account.

## 3. SHA-1 of the signing key

Debug build (what `flutter run` uses):

```bash
keytool -list -v -keystore ~/.android/debug.keystore \
  -alias androiddebugkey -storepass android -keypass android | grep SHA1
```

If `keytool` is not found, use the JDK that Flutter uses:
`/opt/homebrew/opt/openjdk@17/bin/keytool`.

Release build: the SHA-1 of your **upload key**, and, if you use Play App
Signing, also the **App signing key** SHA-1 shown in Play Console under
*Setup > App signing*. An Android OAuth client holds one SHA-1, so create one
Android client per SHA-1 (debug, upload, Play app signing), all with the same
package name.

## 4. Create the OAuth clients

**APIs & Services > Credentials > Create credentials > OAuth client ID**

1. Application type **Android**
   - Package name: `id.personal.to_do_planner`
   - SHA-1: from step 3
2. Application type **Web application** (name it e.g. "Planner server client")
   - No redirect URIs needed.
   - Copy its **Client ID** (`123456-abc.apps.googleusercontent.com`).

## 5. Run or build with the client ID

```bash
flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=123456-abc.apps.googleusercontent.com
flutter build apk --release --dart-define=GOOGLE_SERVER_CLIENT_ID=123456-abc.apps.googleusercontent.com
```

The client ID is not a secret. Keep it out of the code anyway so each build
(debug, staging, release) can use its own.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| Sign-in dialog closes immediately, "Sign-in was cancelled" | Wrong or missing SHA-1 / package name in the Android client, or the Web client ID is not the one passed in `--dart-define`. The Android library reports many setup errors as "cancelled". |
| "not configured correctly for this build" | `clientConfigurationError`: same checklist as above. |
| Account picker shows but sign-in is refused | Your account is not in **Test users** while the app is in Testing. |
| "Google Drive refused access" (403) | Drive API is not enabled for the project, or the Drive is out of space. |
| Works in debug, fails in release | The release SHA-1 (or Play App Signing SHA-1) has no Android client. |
| "Not set up in this build" | The app was built without `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`, or it is not an Android build. |

## Before publishing

- Move the consent screen from **Testing** to **In production** (non-sensitive
  scopes need no Google verification, but check the console).
- Add a privacy policy URL: required for Google sign-in and for the Play Store
  data-safety form (backup files contain the user's task text).
- iOS Drive backup is not set up yet (needs an iOS OAuth client and Info.plist
  entries).


## This project's release key
The release build is signed with `android/upload-keystore.jks`. Its SHA-1,
which the Android OAuth client must list (package `id.personal.to_do_planner`),
is:

```
EE:07:B1:E4:96:89:7B:D2:7A:ED:7F:C7:9E:A3:D3:2E:2B:52:5F:F4
```

Symptom when it is missing: "Continue with Google" appears to cancel by
itself within a second, and Drive backup says it could not sign in. The app
then falls back to the phone's own account chooser for sign-in (no profile
photo and no Drive backup until the client exists). Use **Backup to a file** in
the meantime.
