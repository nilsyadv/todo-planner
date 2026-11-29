class Reminder {
  const Reminder({required this.id, required this.offsetMinutes});

  final String id;

  /// Minutes before the due time. 0 = at the due time.
  final int offsetMinutes;
}

/// Offsets offered in the UI.
const reminderOffsetPresets = <int>[0, 5, 10, 30, 60, 1440];

String reminderOffsetLabel(int minutes) {
  if (minutes == 0) return 'At time';
  if (minutes % 1440 == 0) {
    final d = minutes ~/ 1440;
    return d == 1 ? '1 day before' : '$d days before';
  }
  if (minutes % 60 == 0) {
    final h = minutes ~/ 60;
    return h == 1 ? '1 hour before' : '$h hours before';
  }
  return '$minutes min before';
}

/// Hour at which reminders for date-only tasks are anchored.
const dateOnlyReminderHour = 9;
