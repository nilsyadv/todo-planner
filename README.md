# TODO Planner

An offline-first to-do list and daily planner for Android, built with Flutter. Everything is free:
no ads, no purchases, no subscription. Your data stays on the device unless you choose to back it up.

- Flutter (Material 3), Dart, Riverpod, go_router
- Local SQLite database (Drift) with schema versioning and migrations
- Reminders that ring like an alarm, repeating tasks (RFC 5545 RRULE), calendar and progress views
- Android first, iOS-ready (the home-screen widget and focus blocking are Android only)

## Features

**Tasks**

- Create, edit, complete and delete tasks with subtasks, categories, notes and due dates
- Repeating tasks with complete or skip for a single occurrence, DST-safe
- Quick add: type "call mum tomorrow 6pm !high" and the date, time and priority are understood
- Swipe right to finish, swipe left to delete, long press for quick actions
- Trash with restore, attachments (photos and files), templates, and a missed-tasks banner

**Reminders**

- Reminders ring like an alarm (switchable to quiet notifications), snooze, and "ring again until done"
- Morning and evening daily summaries; reminders are rebuilt after reboot, update and time zone change

**Calendar and progress**

- Day, week and month calendar, with a two-pane layout on tablets
- Progress page: today, weekly stats, streaks, 30-day rate, year heatmap, and a weekly review

**Habits, focus and notes**

- Habits with streaks and rest days
- Pomodoro timer and a full-screen flip Focus clock (study, gym and meditation sounds)
- Focus blocking: cover chosen apps with a "Stay focused" screen during Pomodoro, the clock or a schedule
- Notes with autosave

**Planner and voice**

- AI planner: turn a goal into suggested tasks you review and edit. You bring your own provider key
  (Anthropic, OpenAI or Gemini) and a small self-hosted proxy relays the call
- Speak your goal instead of typing it (speech to text)

**Look and feel**

- 11 themes shown as full wallpapers, own wallpaper photo, font choice, and a matching launcher icon
- Responsive layouts from small phones to tablets, large text and accessibility support
- Home-screen widgets (today's tasks, quick add) on Android

**Your data**

- Sign in with email, Google, or as a guest; every user gets a private database on the device
- Backup to a file or to Google Drive / OneDrive (private app folder only), with auto backup
- Restore keeps a safety copy first; export to CSV and PDF
- App lock with fingerprint or screen lock

## How to run

**Requirements**

- Flutter with Dart `^3.14.0` (check with `flutter --version`)
- Android SDK with platform 37 installed, and JDK 17
- An Android device or emulator
- Node 20+ only if you run the AI planner proxy in `server/`

**Steps**

1. Open a terminal in this folder and fetch packages:

   ```bash
   flutter pub get
   ```

2. Generate the Drift and Riverpod code:

   ```bash
   dart run build_runner build
   ```

3. Run on a connected device or emulator:

   ```bash
   flutter run
   ```

   The first Android build downloads a lot and can take about 15 minutes.

**Other commands**

| Command                           | What it does                                         |
| --------------------------------- | ---------------------------------------------------- |
| `flutter analyze`                 | Lint with `flutter_lints`                            |
| `flutter test`                    | Run all unit and widget tests                        |
| `flutter build apk --debug`       | Check that Gradle and the Kotlin code build          |
| `flutter build appbundle --release` | Release bundle for the Play Store                  |
| `scripts/run_tablet.sh`           | Debug run on the connected device, with the defines  |
| `scripts/build_release.sh`        | Signed AAB and APK into `release/`                   |

**Optional setup**

Google sign-in and Drive backup, Microsoft sign-in, password-reset mail and the AI planner proxy need
keys. Copy `dart_defines.example.json` to `dart_defines.json`, fill in what you use, and run with:

```bash
flutter run --dart-define-from-file=dart_defines.json
```

`dart_defines.json` is git-ignored; keep it private. Without these keys the app still works. Those screens show "Not set up".

## Project structure

```
lib/
  main.dart, app.dart   app root
  core/                 db, notifications, router, theme, time, tenancy, layout, shared widgets
  features/             tasks, categories, calendar and progress, habits, focus, focus_blocking,
                        clock, notes, backup, export, planner, templates, settings, auth,
                        attachments, review, onboarding, trash, widget, about, support
android/                native Kotlin: home widgets, focus blocking, app icon switching
server/                 self-hosted Node proxy for the AI planner (own tests and Dockerfile)
docs/                   setup and release guides
test/                   unit and widget tests; test/support holds fakes for every platform seam
scripts/                run and release helpers
```

Each feature follows `data / domain / presentation`. Widgets talk to providers only, and domain code is
plain Dart with no database types.

## Guides

- [Architecture and database schema](docs/architecture.md)
- [Sign-in setup](docs/sign-in-setup.md)
- [Google Drive backup setup](docs/google-drive-setup.md)
- [AI planner setup](docs/ai-planner-setup.md) and the [proxy server](server/README.md)
- [Focus blocking](docs/focus-blocking.md)
- [Release checklist](docs/release-checklist.md)

## Notes

- `CLAUDE.md` records the design rules and gotchas for contributors, such as the recurrence rules and
  the layout rule that every screen must survive a 320x568 screen at 200% text.
- Not built on purpose: multi-device sync and shared lists (need a server), an iOS widget (needs
  Xcode), two-way calendar sync, and location reminders.
