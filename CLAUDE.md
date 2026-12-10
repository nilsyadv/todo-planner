# To-Do List & Daily Planner (Flutter)

Offline-first to-do list and daily schedule planner. Android first, iOS-ready.

## Stack
- Flutter latest stable, Dart, Material 3. minSdk 24, targetSdk latest.
- State: Riverpod (riverpod_generator). Navigation: go_router.
- DB: Drift (SQLite), schema versioning + migrations from day one.
- Notifications: flutter_local_notifications + timezone + flutter_timezone.
- Recurrence: `rrule` package (RFC 5545 RRULE strings).
- Calendar UI: table_calendar.
- Home widget: home_widget bridge + native Kotlin AppWidgetProvider.
- Backup: google_sign_in + googleapis (Drive `appDataFolder` scope only).
- Voice: speech_to_text.
- AI planner: HTTP call to backend proxy. NEVER embed an API key in the app.
- Reminders ring like an alarm: `alarm` package (see Alarm section). No ads, no purchases: everything is free.
- Tests: flutter_test, mocktail. Lints: flutter_lints (strict).

## Architecture
- Feature-first: `lib/features/<feature>/{data,domain,presentation}`, shared code in `lib/core`.
- Repository pattern between domain and Drift. UI talks to providers only.
- No business logic in widgets. Domain entities are plain Dart classes (no Drift types leak into presentation).
- UUID string ids everywhere.

## Data rules
- Tables: tasks, subtasks, categories, reminders, recurrence_exceptions, task_completions.
- Every row: `id` (UUID), `created_at`, `updated_at`, `deleted_at` (soft delete).
- Recurrence: RRULE string + DTSTART + timezone id on the task. Support complete/skip one occurrence, edit this / this-and-following / all. Handle DST.
- Recurring task details (implemented, Stage 2):
  - `tasks.dueAt` of a recurring task is the series start (DTSTART). `Task.dueAt` in the domain is the *current occurrence*; `Task.seriesStart` is the raw start.
  - Current occurrence = first occurrence on/after start of today that is not completed/skipped. Missed past occurrences are not carried over.
  - Occurrences are computed on floating wall-clock time (package:rrule wants UTC) then mapped into the task's IANA zone (`tasks.timezone`, set when the series is created or its start moved). Always go through `occurrencesOf` / `currentOccurrence` in `domain/recurrence.dart`.
  - Use `zoneLocation(id)` from `core/time/zone_location.dart`, never `tz.getLocation('UTC')` (it throws).
  - package:rrule asserts `after >= start`; `occurrencesOf` clamps for you.
  - Occurrence identity = epoch millis of its instant (stored in task_completions / recurrence_exceptions.occurrence_date).
  - "Edit only this occurrence" (kind `modified` exceptions) is NOT implemented yet.
- Calendar & progress (implemented, Stage 3): `domain/calendar.dart` (`entriesInRange` expands one-off + every occurrence with done/skipped/open status; `DayStat`) and `domain/progress.dart` (`computeProgress`: today, Mon-Sun week, streaks, 30-day rate). Both pure, take `now`/ranges as input.
  - Entry day = local day of the occurrence instant. Skipped never counts as planned. A task counts on its due day even if completed later; undated tasks count on their completion day (progress only).
  - Streak day = at least one completed entry. Today with none yet does not break the streak.
  - Week starts Monday (`startOfWeek`).
- UI gotcha: this app uses `material_ui`, not `flutter/material`. Third-party widgets built on `flutter/material` (e.g. table_calendar's InkWell) need a `flutter/material` `Material` ancestor: see `_MonthView`. Check any new such package with a widget test, not just `flutter analyze`.
- Home widget (implemented, Stage 4, Android only; iOS needs a WidgetKit extension made in Xcode):
  - Native `TodayWidgetProvider.kt` is a pure view. Flutter pushes JSON (`today_tasks`, built by `buildTodayWidgetPayload`) via `WidgetGateway`; keys must match what the Kotlin parses (a test pins them).
  - Taps use `planner://widget/...` URIs: checkbox -> `/complete?...` runs `widgetBackgroundCallback` in a headless engine (own `AppDatabase`, own tz init, reminder resync); plus/title/header -> launch intents handled by `widgetSyncProvider` (`parseWidgetLaunch`).
  - `AppDatabase` uses `shareAcrossIsolates: true` so the widget's background writes reach the open app. Keep it.
  - Manifest sets `flutter_deeplinking_enabled=false` so go_router never sees `planner://` URIs. Do not add other deep links without revisiting that.
  - Widget shows "Tap to refresh" if its data is from another day (no data for the new day until the app runs). Redraws on date/time-zone change and every 30 min.
- Backup (implemented, Stage 5): `features/backup`. `BackupSnapshot` (domain) = every row of every table incl. soft-deleted, drift JSON, `{format:'planner-backup', schemaVersion, createdAt, tables}`; `parse` validates everything (format, version, row types, unique ids, foreign keys) and only throws `BackupException` with user-readable text. `BackupService.restore` saves a safety copy first (`FileSafetyCopyStore`, newest 3), then delete+insert in ONE transaction (rolls back on any failure).
  - When the DB schema changes: bump `schemaVersion` and add an upgrade step in `BackupSnapshot.parse` (marked) so old backups stay restorable. Add a test with an old-format fixture.
  - Drive: `DriveGateway` seam, `GoogleDriveGateway` uses google_sign_in v7 (authenticate + authorizeScopes) and googleapis, scope `drive.appdata` only (hidden app folder), keeps last 5. Android only. Needs `--dart-define=GOOGLE_SERVER_CLIENT_ID=<web client id>`; without it the screen says "Not set up". Setup steps: `docs/google-drive-setup.md`.
  - UI never shows the busy bar while a dialog waits for the user (`_ask`); indeterminate progress also makes `pumpAndSettle` hang in tests.
- AI planner (implemented, Stage 6): `features/planner` + `server/` (self-hosted Node proxy, one dependency `@anthropic-ai/sdk`, `npm test` uses local mock providers). BYO key: the user picks provider (anthropic/openai/gemini), model (free text) and enters their own key; the key is stored with flutter_secure_storage and sent per request as `X-Provider-Key`. The app never holds a developer key.
  - Flow: `PlannerScreen` -> `HttpPlannerApi` -> proxy `/v1/plan` -> `AiPlan.fromJson` (re-validates; the proxy address is configurable) -> `planToDrafts` -> normal `TaskDraft` create. Suggestions are edited with the existing `TaskDetailsFields`.
  - Proxy contract and error codes are in `server/README.md`; the app maps codes in `HttpPlannerApi._errorFor`. Keep both in sync (a test pins the JSON keys the other side reads).
  - Anthropic adapter: official SDK, `output_config.format` json_schema, NO forced `tool_choice`, NO thinking/effort (any model may be chosen), retries without structured outputs / with smaller `max_tokens` on 400, handles `refusal` and `max_tokens` stop reasons. Server-side `fallbacks` were not added because the model is user-chosen.
  - Privacy: consent dialog before first send; only goal text, today, time zone and category names leave the device. Proxy never logs bodies or keys (a test checks).
  - Release builds need `https://` proxy; debug builds allow `http://` (debug manifest sets `usesCleartextTraffic`).
  - Riverpod 3: never call `ref.read` inside `State.dispose()` (capture in `initState`), and use `keepAlive` for notifiers that are only read, or they dispose mid-`await`.
  - Setup for users: `docs/ai-planner-setup.md`.
- Stage 7 (themes, templates, polish):
  - Identity: app name "TODO Planner"; Android id `id.personal.to_do_planner` (hyphens are illegal in Android ids), iOS id `id.personal.to-do-planner`. The id is used by: Kotlin package/dirs, `widget_gateway.dart` provider constant, Google OAuth.
  - Themes: `appThemeOptions` (see Stage 14; all free), `themeById`. Quick picker (`showThemePicker`) on the Tasks app bar + Settings. Settings live in shared_preferences (`AppSettingsStore`).
  - Templates: pure data in `task_template.dart` (relative dates), reviewed through the shared `DraftReview` widget (also used by the AI planner).
  - Layout rule: every screen must survive 320x568 at 200% font. `test/layout_robustness_test.dart` enforces it. Use `Flexible`/`Expanded`+ellipsis in Rows, `Wrap` for control rows, scrollable `AlertDialog`s (`scrollable: true`), and put long headers inside the scrolling list.
  - `test/support/test_app.dart` (`TestApp`) wires every platform seam with fakes; use it for new widget tests. Providers must tolerate missing plugins (catch + defaults) so tests that do not override them still run.
  - Android Lint crashes (NoSuchMethodError in JavaDocParser) on some plugin modules in release builds: `android/build.gradle.kts` disables `lintVital*` for non-app modules. Revisit after an AGP/Gradle upgrade.
  - Release steps, Play Console, data-safety answers: `docs/release-checklist.md`. Architecture and DB schema: `docs/architecture.md`.
- Stages 8-10 (all on-device, no server): DB schema v3 adds `habits`, `habit_logs`, `focus_sessions`, `attachments` (in backups; v1/v2 backups parse with none).
  - Habits (`features/habits`): weekday bitmask (bit0 = Monday), `computeHabitStats` (current/best streak, rest days do not break it, today not done yet does not break it, 30-day rate). Day = `dayKey` yyyy-MM-dd. Drawer > Habits.
  - Weekly review (`features/review`, `/review`, reached from Progress): pure `computeWeeklyReview`; copy-as-text button; includes habits and focus time.
  - App lock (`auth/presentation/app_lock.dart`, Settings > Privacy): `AppLockGate` in the `MaterialApp.builder`, uses `DeviceLock`; relocks after 30 s in the background; `/ring` is never blocked; turning it on in Settings asks for the unlock first.
  - Export: Backup screen > CSV (full Unicode, formula-safe) and PDF (Latin text only: built-in font). `BackupFileGateway.saveBytes`.
  - Ring again until done: Settings `nagMinutes`; `AlarmReminderScheduler` adds 3 repeat alarms (`payload.nag`), kept while the task is open (`_isSnoozeKept`). Alarm mode only. The widget background engine passes `nagMinutes` too, or its resync would cancel them. Ring screen snoozes 5/10/30/60 min.
  - Pomodoro (`features/focus`, `/pomodoro?task=`): pure `Pomodoro` (time injected); finished blocks and >= 60 s partial blocks are saved to `focus_sessions`; task page shows the total. Lengths in Settings.
  - Home: `MissedTasksBanner` (`planReschedule`: open one-off tasks from a past day, 5 a day, undo). Create task: `suggestCategory` chip (keyword guess, never automatic). AI planner: "Plan my week" fills the goal box with open task titles (visible and editable before it is sent).
  - Attachments (`features/attachments`): photos and files on a task, copied to the app's private folder, max 10 per task and 20 MB each; backups keep the rows, NOT the files. No voice notes (no recorder plugin).
  - Quick-add widget: `QuickAddWidgetProvider.kt`, taps `planner://widget/new`.
  - Not built on purpose: multi-device sync and shared lists (need a server), iOS widget (needs Xcode), calendar two-way sync (needs working Google/Outlook OAuth), location reminders (needs background location).
- Stage 11 (focus blocking, Android only, opt-in): Settings > Focus blocking (`features/focus_blocking`, `/focus-blocking`). Settings fields `focusBlocking`, `blockedApps` (package names), `blockSilence`, `blockWithPomodoro`, `blockWithClock`.
  - Native (`android/.../to_do_planner`): `FocusBlockService` (foreground service, type specialUse) polls `ForegroundTracker` (UsageStatsManager events: 1 resumed, 2 paused, 23 stopped) every 0.6 s and shows `BlockOverlay` (a WindowManager TYPE_APPLICATION_OVERLAY view built from plain views, NOT an activity: Android 15 restricts background activity starts) over a blocked app. `SafeApps` are never blocked (this app, launchers, dialer, settings, system UI). `FocusNotificationListener` removes notifications of blocked apps (only reads the package name). `FocusBlockBridge` = MethodChannel `planner/focus_block` (status, openSettings, installedApps, appIcon, start, stop, bypassCount). State lives in SharedPreferences `focus_block` (`FocusBlockPrefs`).
  - Permissions the user grants in system settings: Usage access + Display over other apps (required), Notification access (optional), battery exemption (recommended). `start` fails without the first two.
  - Flutter: `FocusBlocker` (begin/end, provider `focusBlockerProvider`) is called by the Pomodoro screen (focus block only, the break is free) and the Focus clock (study/gym/meditation modes). Screens keep the blocker from `initState` and call `end()` in `dispose`. `FocusBlockGateway` seam, `FakeFocusBlockGateway` in tests.
  - "I need it" on the overlay: 15 s wait, then 5 min for that app; counted in `bypassCount`. Not built: schedules, a strict mode without bypass. A user can always switch the permission off in Android settings. Play Store: needs the usage-access / foreground-service declaration (`docs/focus-blocking.md`).
- Stage 12 (quick wins + tour, branch feature/quick-wins-and-tour):
  - Swipe actions: home task cards swipe right = done (card stays), left = delete (asks first); long press = `showTaskQuickActions` (move to today/tomorrow/Monday/pick a date, star, delete; not for repeating tasks' dates). `moveToDay`/`nextWeekday` in `domain/reschedule.dart`.
  - Quick add: `parseQuickAdd` (`domain/quick_add.dart`, pure, English): dates, times, "in N hours/days", repeats, `!high|!medium|!low`. The create screen shows chips of what was understood; "Use as typed" turns it off; a time adds an "at time" reminder. Plain-space clock labels (DateFormat.jm uses a narrow no-break space).
  - Tablet two-pane: REMOVED (user request). The home page has no right-hand detail pane at any width; a task always opens as its own page (`/tasks/:id`). `TaskDetailScreen(embedded)` and `Responsive.isTwoPane` still exist (calendar uses the latter).
  - Daily summary: `planDailySummaries` (pure) -> `ReminderScheduler.syncSummaries`; ids in `summaryIdBase..+99` so reminder syncs (which cancel only non-summary pending notifications) and summary syncs never touch each other. Always go through `syncNotifications(scheduler, tasks, settings)` (providers, widget background). Settings: morning/evening switches + times.
  - Focus blocking schedules: `BlockSchedule` (days bit0=Mon, start/end minutes, overnight when end <= start; pure, tested). Flutter pushes the list through `FocusBlockGateway.setSchedules` (`focusScheduleSyncProvider`, only when something changed, cleared on sign-out). Native `FocusSchedule.kt` mirrors the rules, arms ONE exact alarm for the next window edge, `FocusScheduleReceiver` applies it (also on boot/update/time change). Schedule sessions use `source = "schedule"`; manual Pomodoro stop re-applies the schedule; the same window is never restarted (it holds "I need it" passes). Keep Dart and Kotlin rules in step.
  - Welcome tour: `/welcome` (`features/onboarding`), once per account: `shouldShowTourProvider` = signed in, not guest, `tourSeen` false and no tasks/notes (an existing user is marked seen silently). `HomeShell` opens it. `TestApp(tour: true)` turns it on in tests (off by default).
  - About page (`/about`, side bar + Settings): version (package_info_plus) and `appFeatureGroups` (`about/domain/app_features.dart`); update that list whenever a feature is added (a test checks the main ones are there). Settings > "Show the tour again".
- Stage 14 (calm themes, new icon, focus dial, production pass):
  - Themes: ALL old themes were removed on request. `appThemeOptions` = 5 eye-comfort themes (Paper, Sage, Mist, Sand, Night shift), all `WallpaperMotif.calm` (flat tinted page, muted accent, soft never-pure-black/white text, `_calm` scheme in app_theme.dart). Night shift is `forceDark`. Unknown/retired saved ids fall back to `defaultThemeId` ('paper'). A test checks every theme for soft text, muted saturation and contrast > 7. Old motifs/frost/plain/hud code is still in wallpaper.dart/app_theme.dart but no theme uses it.
  - App icon: one icon for every theme (squircle gradient + calendar-check glyph), drawn by `tool/gen_icon_test.dart` (`flutter test tool/gen_icon_test.dart`, then `dart run flutter_launcher_icons`). The per-theme icon picker and variant PNGs were deleted; all manifest aliases use `@mipmap/ic_launcher` and the app switches old installs to `Icon_indigo` once (`currentLauncherIcon`). Nav/side bar use `CupertinoIcons` (SF-style) from `cupertino_ui`.
  - Focus clock: `FocusDial` (no boxes; 60-tick second ring, thin digits, glow). The flip cards were deleted.
  - Money insights (`computeInsights`, pure): pace, projection, vs last month, savings rate, biggest expense, top category, next/overdue bills. Progress > Overall details: `overallDetails` (pure).
  - Production: `runGuarded` (`core/diagnostics/error_reporting.dart`) catches framework/async/platform errors, `AppErrorLog` keeps the last 30 in memory, friendly `ErrorWidget` in release; analyzer has `strict-casts` + `strict-raw-types`; `table_calendar` dependency removed.
- Stage 15: nav is a right-centre vertical glass dock (`PillNav`, overlay Stack in HomeShell; auto-hides after 4 s idle, grip to bring back; `dockAutoHideProvider`/`dockIdleProvider`, TestApp turns it off). New purple/sunrise ring icon (`tool/gen_icon_test.dart`). Habits reworked (overview ring, tinted cards, `habit_color.dart` palette + name-based colour suggestion + idea chips). Notes use CupertinoIcons. `harmonize()` (core/theme/harmonize.dart) tones stored category/priority/money colours to the theme at draw time. Google login falls back to the phone account chooser when Google reports a setup problem; Drive needs an Android OAuth client for the release SHA-1 (docs/google-drive-setup.md).
- Stage 13 (reel redesign: Frost theme, hero home, top pills, Money; DB schema v4):
  - Frost theme (`WallpaperMotif.frost`, `_frost` scheme, `displayFont` 'Instrument Serif' for display text styles): cream page, translucent white cards, black pills. Tests never select fonts; keep it that way.
  - Home hero `TodayHero` (`tasks/presentation/widgets/today_hero.dart`): weekday, big %, pebbles (`PebblePainter`), per-category rows (`breakdownByCategory`, pure), 7-day strip with a progress ring per day. Tapping a day still only switches `homeDayProvider`.
  - Top pill row `PillNav` in `HomeShell` (Today/Calendar/Progress = branches, Habits/Notes/Money = pushed pages); the side bar stays. Tests that need the vertical list must not use `find.byType(Scrollable).first` (the pill row scrolls sideways).
  - Money (`features/money`, `/money`, drawer + pill): tables `money_entries`, `bills`, `bill_payments` (cents as ints, day `yyyy-MM-dd`, month `yyyy-MM`). `computeMonthSummary` (pure): left = income - expenses - PAID bills; unpaid bills only show in the bills total. In backups (v1-v3 parse with none). Row Flexible(flex: 0) lays out UNBOUNDED: use ConstrainedBox + FittedBox for amounts.
  - Calendar redesign: `MonthTiles` (glass tile grid, Monday first; replaces table_calendar in the screen, the package is still a dependency), `GlassCard`/`glassDecoration` in `core/widgets/glass.dart` (hero, pill bar, Money, Habits, Notes). Tile titles duplicate list titles: tests scope to `CalendarEntryTile`.
  - Holidays (`features/holidays`): `HolidayGateway` seam, `NagerHolidayGateway` (date.nager.at, free, no key; ONLY year + country code are sent), country from device locale (fallback IN). `holidaysProvider(year)` is autoDispose = refetched every time the calendar opens; offline falls back to the last saved copy in shared_preferences. Tests use `FakeHolidayGateway` (`TestApp` overrides it).
- Backup = full JSON snapshot with schema version. Restore replaces data after confirmation, with a local safety copy first.
- Never hard delete user data except via explicit "empty trash" / restore.

## Product rules
- Everything is FREE: no ads, no premium, no subscription (removed by user request). Do not add ads or paywalls.
- Fullscreen: `SystemUiMode.immersiveSticky` app-wide (main.dart, re-applied on resume by `fullscreenProvider`); never a fixed sidebar: the side bar is always the pull-out drawer. Responsive: `core/layout/responsive.dart` (`Responsive.columns`, `TileRows`): task list and calendar entries are N-column grids by width, calendar is two-pane >= 900dp, form pages max 720dp wide (`_page(form: true)`).
- Multi-tenant: every signed-in user (and the guest) has a private SQLite file + prefixed settings/secure-storage/media (`core/tenancy`, `Account.tenantKey`); the first user to ask inherits the pre-multi-user data (`planner` file, unprefixed settings). Reminders follow the user on screen and are removed on sign out; the widget's background engine reads the active tenant from prefs.
- Forgot password: `AuthController.requestPasswordReset` makes a one-time temp password (own salt/hash, 30 min) and the planner proxy `POST /v1/mail/reset` emails it (`PasswordResetMailer`, `server/src/mail.js`); temp login sets `Account.needsPasswordReset`, router forces `/set-password`; Settings > Change password. Debug builds without a relay show the temp password on screen.
- Saved login (`auth/data/saved_login.dart`, `saved_login_providers.dart`): after an email sign-up/login the home page asks "Log in faster next time?" (`HomeShell` + `saveOfferProvider`); Save keeps email+password in flutter_secure_storage (`auth.saved_login`). The login page then shows "Unlock with fingerprint or screen lock" (`local_auth`, `biometricOnly: false` so pattern/PIN work; `DeviceLock` seam, fake in tests) which runs the normal email login. Password changes update it; "Forget this saved login" clears it. `MainActivity` extends `FlutterFragmentActivity` and the Android themes are AppCompat because the biometric prompt needs both.
- Launcher icon switches (`AppIconSync`) are applied only when the app goes to the background: switching the alias while running closes the app on Samsung.
- Undo popup (`showUndoPopup`): 2 s auto close, "Done" and "Undo" buttons. Task cards (`TaskTile`) have one fixed height (scaled with the font).
- Google button without a Cloud client: native account picker (`planner/accounts` channel, `GoogleAccountPicker`) returns the chosen email (identity only, no password check).
- Categories cannot be deleted while any non-deleted task uses them (`CategoryInUseException`).
- Sign-in: email + password (local accounts, `EmailAuthService`, PBKDF2, secure storage), Google account, guest. No in-app provider setup and no company SSO (removed on purpose). Microsoft button only when built with MS_CLIENT_ID. Docs `docs/sign-in-setup.md`.
- Navigation: NO bottom bar. Side bar (`features/shell` AppDrawer, opened by `MenuButton`/`homeScaffoldKey`) holds the profile (name, email, birthday, gender, photo; editable via `showProfileDialog`), Tasks, Calendar, Progress (was "Mine"), Focus clock (`/focus`, root route), Categories, Templates, Backup, Settings, Help & contact (`/contact`, support email `supportEmail` in contact_screen.dart), Sign out. Tests open pages via Menu tooltip then the Drawer text.
- Notes (`features/notes`, DB schema v2: `Notes` table, migration `createTable`, in backups; old v1 backups parse with no notes). Sidebar -> `/notes`, editor `/notes/new|:id` autosaves on leave/pause, empty new note is dropped, soft delete + undo.
- Theme screen (`/theme`, sidebar under Settings): 11 themes shown as real wallpaper previews (Jarvis = always-dark neon HUD, Orbitron), own wallpaper photo, font (google_fonts, fetched once; tests never select fonts), launcher icon pick independent of theme. No overflow (⋮) menus anywhere: Calendar uses a Day/Week/Month SegmentedButton, Tasks has a Completed chip.
- Auto backup: every 2 h while the app is open + catch-up on open/resume (`AutoBackupService`, switch in Backup screen); keeps the last 12 cloud backups. Not while the app is closed.
- Profile: Google People API (names, photos, birthdays, genders; extra read-only scopes asked at login, best effort) and Graph /me; the person can fill the rest in the profile dialog (kept on device). `Account` carries photoUrl/birthday/gender.
- Focus clock (`features/clock`): immersive full screen + wakelock, two centered square rounded flip cards (hour, minute) + flipping seconds, next event chip under the date, modes Clock/Study/Gym/Meditation with looping synthesized tracks `assets/audio/focus_*.wav` (audioplayers via `FocusAudio` seam, fake in tests), controls auto-hide, tap toggles.
- Smoothness: `FadeSlideIn` entrance animation on lists/cards, FadeForwards page transitions.
- Design: soft theme-tinted background, tinted rounded cards, round "+" FAB.
- Alarm: reminders ring (`features/../core/notifications/alarm_*`, `AlarmReminderScheduler`, `RingScreen` at `/ring`); Settings "Ring like an alarm" switches to quiet notifications. Auto "At time" reminder when a time is picked. Asset `assets/audio/alarm.wav`.
- Login (required): first route `/login` (`features/auth`): email/Google/guest; router redirect on `authControllerProvider`; `/ring` is exempt. Setup: `docs/sign-in-setup.md`. Tests: `TestApp(signedIn: ...)`, `fake_auth.dart`; tests that do not use TestApp must override `accountStoreProvider`.
- Theme = whole look: `WallpaperTheme` (ThemeExtension in `core/theme/wallpaper.dart`: gradient, card surface, motif) painted by `Wallpaper` around EVERY page (router `_page`), scaffolds are transparent. Per-theme launcher icon via manifest `Icon_<theme>` activity-aliases + `MainActivity` channel `planner/app_icon` (assets generated into res/, setting "Change the app icon too").
- Backup destination follows the sign-in: Google account -> Drive appDataFolder, Microsoft account -> OneDrive approot (`OneDriveGateway`, Graph via http, tokens in secure storage, same `DriveGateway` seam; `driveGatewayProvider` picks). Setup `docs/sign-in-setup.md`.
- Mine: year heatmap like GitHub contributions (`ProgressStats.year`), segmented bars. Tasks home: greeting, category cards, whole screen is one `CustomScrollView`.
 Logo: `assets/icon` + `dart run flutter_launcher_icons`.
- Accessibility (semantics, text scaling, contrast), l10n-ready (intl + ARB, English only for now), empty/error/loading states on every screen.

## Android rules
- Runtime-handle POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM (fallback to inexact + settings deep link), RECORD_AUDIO, READ/WRITE_CALENDAR.
- RECEIVE_BOOT_COMPLETED receiver reschedules all reminders. Also on app update and timezone change.
- No legacy storage permissions. Use system file picker.
- flutter_local_notifications needs compileSdk >= 37 and core library desugaring (set in `android/app/build.gradle.kts`). Needs Android SDK platform 37 installed.
- Reminders are rebuilt (cancel pending + reschedule soonest 50) on every task change, app start and resume. Widget/unit tests must override `reminderSchedulerProvider` with `FakeReminderScheduler` (`test/support`).
- Tests that touch recurrence must call `tz_data.initializeTimeZones()` in `setUpAll`.
- Native Kotlin goes under `android/app/src/main/kotlin/...`. Show it fully when added.

## Process: staged, STOP after each stage and wait for "confirm"
1. Project setup, Drift schema, migrations, task CRUD, categories, subtasks.
2. Reminders and recurrence (with unit tests).
3. Calendar views and Progress page.
4. Home widget.
5. Backup (JSON + Drive).
6. AI planner (+ small backend proxy spec/code).
7. Themes, templates, polish (ads/premium dropped).

Each stage delivers only its own code, plus: files changed list, run/build commands, manual test checklist, "Done when" criteria, known limitations.

## Commands
```bash
flutter pub get
dart run build_runner build   # drift + riverpod codegen
flutter analyze
flutter test
flutter run
flutter build appbundle --release
flutter build apk --debug      # verifies Gradle + Kotlin (widget); first run ~15 min (downloads)
```

Android toolchain on this Mac (Homebrew): JDK 17 `/opt/homebrew/opt/openjdk@17`, SDK `/opt/homebrew/share/android-commandlinetools` (platforms 36/37.0, build-tools 36/37, platform-tools; Gradle also pulled NDK + CMake + platform 35). `flutter config` already points at them; for raw `gradlew`/`sdkmanager` export `JAVA_HOME` and `ANDROID_HOME` to those paths.

## Ask the user before choosing
AI provider/backend hosting, lifetime vs subscription setup, app name / package id.

- Stage 16 (login/backup rework): login page = app icon + one Google button (`login_screen.dart`); a previous user also gets a fingerprint/face quick unlock (`AccountStore.loadLast`, `AuthController.quickLogin`); sign-out loader only says "Signing out…" (backup runs quietly inside); no email/password form, no guest. A first Google sign-in goes to `/signup` (`SignupScreen`, `pendingSignupProvider`, `AuthController.signIn` returns `SignInOutcome`; "known" = tenant registry has the key, `TenantRegistry.isKnown/adopt`). No phone-chooser fallback on Google errors. Drive backup uses the app's Google account (`GoogleDriveGateway(accountEmail:)`, token via `GoogleAccountPicker.accessToken`), never asks to connect. `AutoBackupService.backupNow` runs on app hide/pause/detach and on sign-out (`confirmSignOut` shows a loader with steps); exactly ONE backup kept (`driveBackupsToKeep = 1`). Backup screen shows the Drive email. Icon recoloured to calm warm palette (`tool/gen_icon_test.dart`).
