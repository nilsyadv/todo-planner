import 'package:material_ui/material_ui.dart';

/// One thing the app can do, for the About page.
class AppFeature {
  const AppFeature(this.icon, this.title, this.description);

  final IconData icon;
  final String title;
  final String description;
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
      Icons.view_week_outlined,
      'Home day strip',
      "See today's tasks, or tap any day this week without leaving the page.",
    ),
    AppFeature(
      Icons.swipe,
      'Swipe and long-press',
      'Swipe right to finish, left to delete; long-press to move a task to '
          'tomorrow, Monday or any date.',
    ),
    AppFeature(
      Icons.event_busy,
      'Missed tasks',
      'One tap moves everything that slipped to today, with undo.',
    ),
    AppFeature(
      Icons.calendar_month,
      'Calendar',
      'Day, week and month tiles; list and calendar side by side on tablets. '
          'Public holidays for your country are fetched from the internet each '
          'time (only the year and country are sent) and saved for offline.',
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
      'Focus blocks and breaks; the time is saved per task.',
    ),
    AppFeature(
      Icons.self_improvement,
      'Focus clock',
      'Full-screen clock with a ring of ticking seconds and the next event, and study, gym and '
          'meditation modes with sound (or your own song).',
    ),
    AppFeature(
      Icons.block,
      'Focus blocking',
      'Cover apps like Instagram and WhatsApp while you focus, silence '
          'their notifications, and block on a schedule.',
    ),
  ]),
  AppFeatureGroup('Track your progress', Icons.insights_outlined, [
    AppFeature(
      Icons.local_fire_department_outlined,
      'Habits',
      'Streaks with rest days, a week of dots, and a 30-day rate.',
    ),
    AppFeature(
      Icons.show_chart,
      'Progress',
      'Year heatmap, streaks, this week and your completion rate.',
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
      'Colour, pin, search; saved as you type.',
    ),
    AppFeature(
      Icons.account_balance_wallet_outlined,
      'Money',
      'What is left this month, expenses by category, monthly bills to tick '
          'off and income. Stays on your device.',
    ),
    AppFeature(
      Icons.attach_file,
      'Attachments',
      'Keep photos and files with a task.',
    ),
    AppFeature(
      Icons.category_outlined,
      'Categories',
      'Group tasks by colour and filter the home page.',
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
      '5 calm themes',
      'Paper, Sage, Mist, Sand and a warm Night shift: muted colours and soft '
          'text, made to be easy on the eyes.',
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
      'Phone to tablet, large text, and a pull-out side bar.',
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
      'To a file, Google Drive or OneDrive, automatically when you close the app or sign out; '
          'restore with a safety copy first.',
    ),
    AppFeature(
      Icons.file_download_outlined,
      'Export',
      'Your tasks as CSV or PDF.',
    ),
    AppFeature(
      Icons.undo,
      'Undo and recovery',
      'Deleted tasks, notes and habits can be undone.',
    ),
  ]),
  AppFeatureGroup('Accounts', Icons.person_outline, [
    AppFeature(
      Icons.mail_outline,
      'One-tap sign in',
      'Continue with Google. Outlook, Apple and Yahoo are coming soon.',
    ),
    AppFeature(
      Icons.fingerprint,
      'Faster login',
      'Save your login and unlock it with your fingerprint or screen lock.',
    ),
    AppFeature(
      Icons.lock_reset,
      'Forgot password',
      'A temporary password is emailed; you choose a new one in the app.',
    ),
  ]),
];

/// How many features there are in all.
int get featureCount =>
    appFeatureGroups.fold(0, (sum, g) => sum + g.features.length);
