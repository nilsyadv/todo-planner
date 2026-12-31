import 'package:material_ui/material_ui.dart';

/// One "how do I…" of the quick guide on the About page.
class GuideStep {
  const GuideStep(this.icon, this.title, this.text, this.path);

  final IconData icon;
  final String title;
  final String text;

  /// The page it is about; a tap opens it.
  final String path;
}

/// The shortest way to use each part of the app. Names in quotes are the
/// words on the buttons: keep them the same as in the app.
const quickGuide = <GuideStep>[
  GuideStep(
    Icons.add_task,
    'Add a task',
    'On Today tap + and type "Call mum tomorrow at 6pm". The date, the time '
        'and a reminder are filled in for you.',
    '/tasks/new',
  ),
  GuideStep(
    Icons.touch_app_outlined,
    'Change a task fast',
    'Tap the circle to finish it. Hold the task to move it to tomorrow or '
        'another day, star it or delete it.',
    '/home',
  ),
  GuideStep(
    Icons.calendar_month,
    'Plan the week',
    'In Calendar hold a task and drag it to a day or an hour. Tap a free hour '
        'to add one. "To plan" lists what has no day yet.',
    '/calendar',
  ),
  GuideStep(
    Icons.flag_outlined,
    'Reach a goal this month',
    'Tap "New goal", split it into steps and spread them over the month. '
        'The goal shows the next step to put on today.',
    '/goals',
  ),
  GuideStep(
    Icons.timer_outlined,
    'Focus on one task',
    'In Pomodoro pick a task from the plan and press Start. Four rounds, then '
        'a long break. Every timer is kept in the history.',
    '/pomodoro',
  ),
  GuideStep(
    Icons.fullscreen,
    'Use the Focus clock',
    'Tap the screen to show the buttons: start the timer, choose Study, Gym '
        'or Calm, or switch between black and the app colours.',
    '/focus',
  ),
  GuideStep(
    Icons.app_blocking_outlined,
    'Block distracting apps',
    'Pick the apps, allow the two permissions once and turn on "Block apps '
        'while I focus". The apps are then covered while you focus.',
    '/focus-blocking',
  ),
  GuideStep(
    Icons.local_fire_department_outlined,
    'Keep a habit',
    'Add a habit and the days it is for. Tick it on Today; rest days do not '
        'break the streak.',
    '/habits',
  ),
  GuideStep(
    Icons.account_balance_wallet_outlined,
    'Know what you can spend',
    'Add your income and your bills. Money then shows what is left for each '
        'day of the month.',
    '/money',
  ),
  GuideStep(
    Icons.cloud_upload_outlined,
    'Keep your data safe',
    'Connect Google Drive, or save a backup file. With automatic backup on, '
        'it runs when you close the app.',
    '/backup',
  ),
];
