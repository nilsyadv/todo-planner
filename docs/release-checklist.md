# Release checklist: TODO Planner

Work through this top to bottom before the first Play Store release. Everything
marked **you** needs an account or a decision only you can make.

## 0. Identity

| | Value |
|---|---|
| App name | TODO Planner |
| Android package id | `id.personal.to_do_planner` (Android ids cannot contain `-`) |
| iOS bundle id | `id.personal.to-do-planner` (iOS is not set up for release yet) |

The package id is permanent once published. It is baked into: the Google OAuth
Android client and the home screen widget.

## 1. Signing key (you)

Create the upload key once and **back it up** (losing it means you cannot update
the app, unless you use Play App Signing, which you should):

```bash
/opt/homebrew/opt/openjdk@17/bin/keytool -genkey -v -keystore ~/todo-planner-upload.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Create `android/key.properties` (git-ignored):

```
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=/Users/you/todo-planner-upload.jks
```

Without that file a release build is signed with the **debug key** and Gradle
prints a warning. That build cannot be published.

SHA-1 of the upload key (needed for Google sign-in, see
`docs/google-drive-setup.md`):

```bash
keytool -list -v -keystore ~/todo-planner-upload.jks -alias upload | grep SHA1
```

Turn on **Play App Signing** in Play Console. Google then re-signs with its own
key: add *that* SHA-1 (Play Console > Setup > App signing) as another Android
OAuth client too.

## 1b. Keystore created for this project
`android/upload-keystore.jks` + `android/key.properties` (alias `upload`) were
generated for the first production build. **Back both files up now** (they are
git-ignored). Play App Signing lets Google reset a lost upload key, but only if
you enrolled the app in it. Output of the last build: `release/`
(`todo-planner-1.0.0-10001.aab` for Play, the `.apk` for direct installs,
`debug-symbols/` for de-obfuscating crash traces).

## 2. Build

```bash
export ANDROID_HOME=/opt/homebrew/share/android-commandlinetools
export JAVA_HOME=/opt/homebrew/opt/openjdk@17

flutter build appbundle --release \
  --dart-define=GOOGLE_SERVER_CLIENT_ID=123456-abc.apps.googleusercontent.com \
  --dart-define=PLANNER_PROXY_URL=https://planner.example.com
# -> build/app/outputs/bundle/release/app-release.aab
```

What each setting does and what happens if it is missing:

| Setting | If missing |
|---|---|
| `GOOGLE_SERVER_CLIENT_ID` | Drive backup shows "Not set up in this build" |
| `PLANNER_PROXY_URL` | The AI planner asks the user for the proxy address |

Bump `version:` in `pubspec.yaml` (`1.0.0+1`: the part after `+` is the
versionCode and must rise with every upload).

## 3. Play Console (you)

### Store listing
- Name, short and full description, screenshots (phone), feature graphic,
  **app icon** (done: `assets/icon/`, regenerate with
  `dart run flutter_launcher_icons`).
- **Privacy policy URL** is required (Google / Microsoft sign-in, backups).

### App content
- **Ads:** "No, my app does not contain ads".
- **Target audience:** adults / general.
- **Content rating** questionnaire.
- **Data safety.** Declare what is collected by the app and its SDKs:

| Data | Why | Shared | Notes |
|---|---|---|---|
| Email address | Optional Google sign-in for Drive backup | No (stays between the user and Google) | Only if the user signs in |
| User content (task text) | Optional AI planner: the goal text goes to the proxy and AI provider the **user** configured | Yes, with the user's chosen AI provider | Only when the user uses the planner. State it in the privacy policy |
| Backups | Optional, in the user's own hidden Drive folder | No | |
| Country (from the device region) | Calendar public holidays: the year and a two-letter country code are requested from date.nager.at and, for India, Google's public holiday calendar | No (not collected by the developer; the request carries no account or task data) | Always on; the last answer is kept for offline use |

  Data is encrypted in transit (HTTPS). Say how users can have data deleted:
  uninstall removes on-device data; Drive backups are deleted from the user's
  own Google account.
- **Permissions that need an explanation:** `SCHEDULE_EXACT_ALARM` (reminders
  fire on time), `RECORD_AUDIO` (dictating a goal, optional), `POST_NOTIFICATIONS`,
  `RECEIVE_BOOT_COMPLETED` (reschedule reminders after reboot).
  `BLUETOOTH*` come from the speech plugin (Bluetooth headsets); remove them in
  `AndroidManifest.xml` if you do not want to explain them.

## 4. Google Drive backup (you)

`docs/google-drive-setup.md`. Use the **upload key** SHA-1 for local release
tests and the **Play App Signing** SHA-1 for store builds.

## 6. AI planner proxy (you)

Deploy `server/` behind HTTPS (`server/README.md`), set `PROXY_ACCESS_TOKEN`,
and put its address in `PLANNER_PROXY_URL`. Mention in the privacy policy that
goals are sent to the AI provider the user chose.

## 7. Before every upload

```bash
flutter analyze
flutter test
(cd server && npm test)
flutter build appbundle --release ...   # section 2
```

Then on a real device from the Internal testing track:

- [ ] Add a task with a reminder 2 minutes ahead: it fires. Reboot, repeat.
- [ ] Android 14+: "Alarms & reminders" banner appears and works.
- [ ] Add the home screen widget: tick a task, plus button, tap a title.
- [ ] Calendar month / week / day, Mine page.
- [ ] Export a backup, delete the app data, import it. Drive backup and restore.
- [ ] AI planner with each provider you support.
- [ ] Font size 200% and a small phone: no cut-off text.
- [ ] Dark mode, every color theme.

## Known gaps

- Default Flutter splash.
- iOS: no widget extension, no Drive setup, notification and
  deep-link handling untested.
- Text is English only and not yet in ARB files (no `intl` extraction).
