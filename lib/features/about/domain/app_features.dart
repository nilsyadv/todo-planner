import 'package:material_ui/material_ui.dart';

/// One thing the app can do, for the About page.
class AppFeature {
  const AppFeature(
    this.icon,
    this.title,
    this.description, {
    this.isNew = false,
  });

  final IconData icon;
  final String title;
  final String description;

  /// Added or rebuilt lately: the About page marks it "New".
  final bool isNew;
}

class AppFeatureGroup {
  const AppFeatureGroup(this.title, this.icon, this.features);

  final String title;
  final IconData icon;
  final List<AppFeature> features;
}

/// Every feature, by area. The About page shows exactly this list, so keep it
/// in step with the app: a test checks it is complete and well formed.
const appFeatureGroups = <AppFeatureGroup>[
  AppFeatureGroup('Plan your day', Icons.today, [
    AppFeature(
      Icons.checklist,
      'Tasks',
      'Due date and time, priority, star, notes, subtasks and categories.',
    ),
    AppFeature(
      Icons.event_repeat,
      'Repeating tasks',
      'Daily to yearly, custom rules; finish or skip a single day.',
    ),
    AppFeature(
      Icons.auto_awesome,
      'Smart quick add',
      'Type "Call mum tomorrow at 6pm" or "Gym every monday 7am": dates, '
          'times, repeats and !high are understood.',
    ),
    AppFeature(
      Icons.search,
      'Search',
      'Find any task by a word or a category, done and undated ones too.',
    ),
    AppFeature(
      Icons.touch_app_outlined,
      'Long-press',
      'Move a task to tomorrow, Monday or any date, star or delete it.',
    ),
    AppFeature(
      Icons.event_busy,
      'Missed tasks',
      'One tap moves what slipped to today, or to the next days when today is full (5 tasks a day).',
    ),
    AppFeature(
      Icons.home_outlined,
      'Today',
      'The start page follows your day: plan the first task in the morning, see the next one during the day, settle what is left in the evening. The whole day sits on one line.',
      isNew: true,
    ),
    AppFeature(
      Icons.water_drop_outlined,
      'Water, sleep and mood',
      'Log them with one tap on Today. Water has a 3 L goal you can change and an alert at 7 PM; bedtime and wake-up show how long you slept.',
      isNew: true,
    ),
    AppFeature(
      Icons.flag_outlined,
      'Monthly goals',
      'Steps, days of a habit, or an amount. See if you are on track, spread the steps over the month, put the next one on today and carry unfinished goals over.',
      isNew: true,
    ),
    AppFeature(
      Icons.calendar_month,
      'Calendar',
      'Day, week and month. Hold a task and drag it to another day or hour, tap a free hour to add one, and give a day to everything under "To plan". Public holidays of your country are fetched from the internet (only the year and the country are sent).',
      isNew: true,
    ),
    AppFeature(
      Icons.dashboard_customize_outlined,
      'Templates',
      'Ready-made sets of tasks you review before adding.',
    ),
    AppFeature(
      Icons.psychology_alt_outlined,
      'AI planner',
      'Turn a goal, or "Plan my week", into a plan. Bring your own key; '
          'speak your goal if you like.',
    ),
  ]),
  AppFeatureGroup('Reminders', Icons.alarm, [
    AppFeature(
      Icons.alarm,
      'Alarm-style reminders',
      'They ring like an alarm, even on the lock screen, and survive a '
          'reboot. A quiet-notification mode is one switch away.',
    ),
    AppFeature(
      Icons.snooze,
      'Snooze and ring again',
      'Snooze for 5, 10, 30 minutes or an hour; "Ring again until done" '
          'repeats a missed reminder.',
    ),
    AppFeature(
      Icons.wb_sunny_outlined,
      'Daily summary',
      'An optional morning plan and evening check-in.',
    ),
  ]),
  AppFeatureGroup('Focus', Icons.timer_outlined, [
    AppFeature(
      Icons.timer_outlined,
      'Pomodoro',
      'Rounds of focus and breaks, with a plan of sessions per task, a daily goal and an optional sound. The timer runs on while you use other pages.',
      isNew: true,
    ),
    AppFeature(
      Icons.history,
      'Focus history',
      'Every timer of the week, day by day against your goal, with the task it was for and whether it was stopped early.',
      isNew: true,
    ),
    AppFeature(
      Icons.self_improvement,
      'Focus clock',
      'A full-screen flip clock whose digits fill up as time passes. It shows your free time until the next task, runs the Pomodoro timer, and has study, gym and calm music or your own song. Black or in the app colours.',
      isNew: true,
    ),
    AppFeature(
      Icons.block,
      'Focus blocking',
      'Cover apps like Instagram and WhatsApp while you focus, silence their notifications, and block on a schedule or with one switch on the Focus clock.',
    ),
  ]),
  AppFeatureGroup('Track your progress', Icons.insights_outlined, [
    AppFeature(
      Icons.local_fire_department_outlined,
      'Habits',
      'Streaks with rest days, the week from Monday to Sunday, a 30-day rate and the monthly goal of a habit.',
    ),
    AppFeature(
      Icons.show_chart,
      'Progress',
      'Week: score, streak, what stands out, goals, habits, water and sleep. Month: done and planned, by category and by month. Year: heatmap and totals.',
      isNew: true,
    ),
    AppFeature(
      Icons.insights_outlined,
      'Weekly review',
      'Done, missed, best day, habits and focus time; copy it as text.',
    ),
  ]),
  AppFeatureGroup('Capture', Icons.edit_note, [
    AppFeature(
      Icons.sticky_note_2_outlined,
      'Notes',
      'Colour, pin, search; saved as you type. One tap makes a task of a '
          'note.',
    ),
    AppFeature(
      Icons.account_balance_wallet_outlined,
      'Money',
      'What you can spend a day, everyday spending by day, what you keep at this pace, bills to pay and income. Tap a category to see its expenses. Stays on your device.',
      isNew: true,
    ),
    AppFeature(
      Icons.attach_file,
      'Attachments',
      'Keep photos and files with a task. They stay on this device: backups do not include them.',
    ),
    AppFeature(
      Icons.category_outlined,
      'Categories',
      'Group tasks by colour; tap one to see its tasks.',
    ),
  ]),
  AppFeatureGroup('Home screen', Icons.widgets_outlined, [
    AppFeature(
      Icons.widgets_outlined,
      'Widgets',
      "A Today widget to tick tasks off, and a one-tap Add a task widget.",
    ),
  ]),
  AppFeatureGroup('Make it yours', Icons.palette_outlined, [
    AppFeature(
      Icons.palette_outlined,
      'Daylight, Glass + 5 calm themes',
      'Daylight (default): white cards on soft lavender light, navy and '
          'lime. Glass: frosted cards on indigo and peach light. Or '
          'Paper, Sage, Mist, Sand and a warm Night shift: muted and easy on '
          'the eyes.',
    ),
    AppFeature(
      Icons.photo_outlined,
      'Your own look',
      'Use your own wallpaper photo and pick a font.',
    ),
    AppFeature(
      Icons.animation,
      'Smooth, iOS-style motion',
      'Swipe-back pages, rubber-band scrolling and springy taps.',
    ),
    AppFeature(
      Icons.tablet_mac,
      'Made for every screen',
      'Phone and tablet, upright or sideways, also with large text.',
    ),
  ]),
  AppFeatureGroup('Privacy and your data', Icons.lock_outline, [
    AppFeature(
      Icons.cloud_off_outlined,
      'Offline first',
      'Everything lives on your phone, private to each account.',
    ),
    AppFeature(
      Icons.lock_outline,
      'App lock',
      'Fingerprint, face or screen lock when the app opens.',
    ),
    AppFeature(
      Icons.cloud_upload_outlined,
      'Backup and restore',
      'To a file or to Google Drive, by itself when you close the app or sign out. A safety copy is made before every restore.',
    ),
    AppFeature(
      Icons.file_download_outlined,
      'Export',
      'Your tasks as CSV or PDF.',
    ),
    AppFeature(
      Icons.undo,
      'Undo',
      'Deleted tasks, notes, habits, goals and expenses can be brought back right after.',
    ),
  ]),
  AppFeatureGroup('Accounts', Icons.person_outline, [
    AppFeature(
      Icons.mail_outline,
      'Sign in with Google',
      'Continue with your Google account; no extra password.',
    ),
    AppFeature(
      Icons.fingerprint,
      'Quick unlock',
      'Come back with your fingerprint or face after signing out.',
    ),
  ]),
];

/// How many features there are in all.
int get featureCount =>
    appFeatureGroups.fold(0, (sum, g) => sum + g.features.length);
