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
      'Works offline: your data stays on your phone',
      'No ads, no subscription',
      'Back up to Google Drive or OneDrive when you want',
    ],
  ),
  TourPage(
    icon: Icons.today,
    title: 'Your day at a glance',
    body:
        'The home page shows what is on today. Tap a day in the strip to see '
        'that day without leaving the page.',
    points: [
      'Swipe a task right to finish it, left to delete it',
      'Long-press to move it to tomorrow or Monday',
      'Type "Call mum tomorrow at 6pm": the date and time are understood',
    ],
  ),
  TourPage(
    icon: Icons.alarm,
    title: 'Reminders that really ring',
    body: 'Reminders ring like an alarm, even with the phone locked.',
    points: [
      'Snooze for 5, 10, 30 minutes or an hour',
      '"Ring again until done" repeats a missed reminder',
      'Optional morning plan and evening check-in',
    ],
  ),
  TourPage(
    icon: Icons.timer_outlined,
    title: 'Stay focused',
    body: 'Work in focus blocks and keep distractions out.',
    points: [
      'Pomodoro timer that logs focus time per task',
      'Focus clock with study, gym and meditation sounds',
      'Block apps like Instagram and WhatsApp, on a schedule too',
    ],
  ),
  TourPage(
    icon: Icons.local_fire_department_outlined,
    title: 'Habits, notes and progress',
    body: 'Build streaks, jot things down and see how your week went.',
    points: [
      'Habits with streaks and rest days',
      'Notes, photos and files on tasks',
      'A weekly review and a year heatmap in Progress',
    ],
  ),
  TourPage(
    icon: Icons.palette_outlined,
    title: 'Make it yours',
    body: 'Pick a look, lock the app, and keep your data safe.',
    points: [
      '12 themes, including the clean white Sendcircle',
      'Fingerprint or screen lock for the app',
      'Export to CSV or PDF, restore from a backup',
    ],
  ),
];
