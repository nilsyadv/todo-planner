import 'package:material_ui/material_ui.dart';

/// One slide of the welcome tour.
class TourPage {
  const TourPage({
    required this.icon,
    required this.title,
    required this.body,
    required this.points,
  });

  final IconData icon;
  final String title;
  final String body;

  /// Short bullet points under the text.
  final List<String> points;
}

/// What the tour says. Plain data, so a test can check it and the About page
/// can reuse the wording.
const tourPages = <TourPage>[
  TourPage(
    icon: Icons.waving_hand,
    title: 'Welcome to TODO Planner',
    body: 'Plan your day and keep your focus. Everything is free.',
    points: [
      'Works offline: your data stays on your device',
      'No ads, no subscription',
      'Back up to Google Drive or to a file when you want',
    ],
  ),
  TourPage(
    icon: Icons.today,
    title: 'Today follows your day',
    body:
        'Plan in the morning, see what is next, and settle what is left in '
        'the evening.',
    points: [
      'Type "Call mum tomorrow at 6pm": the date and time are understood',
      'Hold a task to move, star or delete it',
      'Log water, sleep, mood and habits with one tap',
    ],
  ),
  TourPage(
    icon: Icons.calendar_month,
    title: 'Plan the week and the month',
    body: 'Give your tasks a day, and your month a goal.',
    points: [
      'Calendar: hold a task and drag it to a day or an hour',
      'Goals: small steps, spread over the month',
      'Reminders ring like an alarm, even with the screen locked',
    ],
  ),
  TourPage(
    icon: Icons.timer_outlined,
    title: 'Stay focused',
    body: 'Work in rounds and keep distractions out.',
    points: [
      'Pomodoro with a plan and a history of every timer',
      'A full-screen flip clock with study, gym and calm music',
      'Block apps like Instagram and WhatsApp, on a schedule too',
    ],
  ),
  TourPage(
    icon: Icons.insights_outlined,
    title: 'Habits, money and progress',
    body: 'Small things every day, and how they add up.',
    points: [
      'Habits with streaks and rest days',
      'Money shows what you can spend a day',
      'Progress by week, month and year',
    ],
  ),
  TourPage(
    icon: Icons.palette_outlined,
    title: 'Make it yours',
    body: 'Pick a look, lock the app, and keep your data safe.',
    points: [
      '7 themes, your own wallpaper and font',
      'Fingerprint or screen lock for the app',
      'Settings > About has a quick guide',
    ],
  ),
];
