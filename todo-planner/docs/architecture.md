# Architecture

Flutter app, feature-first, offline-first. State: Riverpod. Storage: Drift
(SQLite). Rules and gotchas live in `CLAUDE.md`; user-facing setup is in the
other files in this folder.

## Folder structure

```
lib/
  main.dart, app.dart               app root, theme, starts background syncs
  core/
    db/        tables.dart, app_database.dart   Drift schema, migrations, seed
    notifications/   reminder scheduling (flutter_local_notifications)
    providers/       database, clock ("today"), local time zone
    router/          go_router: 3 tabs + full-screen routes
    theme/           Material 3 theme from a seed color
    time/            IANA zone helpers (UTC is special-cased)
  features/
    tasks/       data/ domain/ presentation/    CRUD, recurrence, calendar, Mine
    categories/  data/ domain/ presentation/
    widget/      data/ domain/ presentation/    home screen widget glue
    backup/      data/ domain/ presentation/    JSON export/import, Google Drive
    planner/     data/ domain/ presentation/    AI planner (client of server/)
    templates/   domain/ presentation/          built-in task templates
    settings/    data/ domain/ presentation/    themes, preferences
    clock/       domain/ presentation/          Flip clock, next event countdown
android/app/src/main/kotlin/.../TodayWidgetProvider.kt   native widget (pure view)
server/          self-hosted Node proxy for the AI planner (own tests, Dockerfile)
test/            unit + widget tests, test/support = fakes for every platform seam
docs/            setup and release guides
```

Layers inside a feature: `domain/` is plain Dart (no Flutter widgets, no Drift
types in entities), `data/` implements repositories and talks to platforms,
`presentation/` has Riverpod providers and screens. Every platform dependency
(Drive, alarms, notifications, widget, microphone, file picker) sits
behind a small interface so tests use fakes (`test/support/`).

## Database schema (Drift, schema version 3)

Every table has `id` (UUID text, primary key), `created_at`, `updated_at`,
`deleted_at` (soft delete; null = live).

| Table | Columns |
|---|---|
| `categories` | `name`, `color_value`, `sort_order` |
| `tasks` | `title`, `notes`, `category_id` -> categories, `priority` (0-3), `is_starred`, `is_done`, `completed_at`, `due_at`, `has_due_time`, `rrule`, `timezone` |
| `subtasks` | `task_id` -> tasks, `title`, `is_done`, `sort_order` |
| `reminders` | `task_id` -> tasks, `offset_minutes`, `enabled` |
| `recurrence_exceptions` | `task_id` -> tasks, `occurrence_date`, `kind` (`skipped`), `override_json` (unused) |
| `task_completions` | `task_id` -> tasks, `occurrence_date`, `completed_at` |
| `notes` (v2) | `title`, `body`, `color_value`, `is_pinned` |
| `habits` (v3) | `name`, `color_value`, `weekdays` (bit 0 = Monday), `sort_order` |
| `habit_logs` (v3) | `habit_id` -> habits, `day` (yyyy-MM-dd); soft deleted when unticked |
| `focus_sessions` (v3) | `task_id` -> tasks (nullable), `started_at`, `seconds` |
| `attachments` (v3) | `task_id` -> tasks, `name`, `path` (app private folder), `kind` (image/file), `size_bytes` |

- For a recurring task `due_at` is the series start (DTSTART) and `rrule` an RFC
  5545 string evaluated in `timezone` (an IANA name).
- Foreign keys are enforced (`PRAGMA foreign_keys = ON`).
- When the schema changes: bump `schemaVersion`, add an `onUpgrade` step, and add
  the matching upgrade step to `BackupSnapshot.parse` so old backups restore.

## Main flows

- **Reminders:** any task change -> `reminderSyncProvider` -> `planNotifications`
  (soonest 50) -> cancel pending + reschedule. Boot/app-update handled by the
  plugin's receiver; time-zone change handled on next app resume.
- **Home widget:** task change -> JSON (`today_tasks`) -> native widget redraws.
  A checkbox tap runs Dart in a headless engine, writes through the shared
  Drift connection, then refreshes the widget and reminders.
- **Backup:** `BackupService` snapshot (all tables incl. trash) -> file or Drive
  `appDataFolder`; restore = validate, safety copy, one transaction.
- **AI planner:** `PlannerScreen` -> `HttpPlannerApi` -> `server/` -> user's AI
  provider with the user's own key -> validated plan -> `DraftReview` -> normal
  task creation.

## Testing

`flutter test` (unit + widget, no device) and `cd server && npm test` (local
mock providers). `test/layout_robustness_test.dart` renders every screen at
320x568 with a 200% font and fails on any overflow. `flutter build apk --debug`
and `--release` check the Android side compiles.
