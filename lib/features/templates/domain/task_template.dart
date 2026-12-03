import 'package:flutter/widgets.dart';

import '../../categories/domain/category.dart';
import '../../tasks/domain/recurrence.dart';
import '../../tasks/domain/task.dart';

/// One task of a template. Dates are relative, so a template works whenever
/// it is used: [dayOffset] days from today, or the next [weekday].
class TemplateTask {
  const TemplateTask(
    this.title, {
    this.notes,
    this.dayOffset,
    this.weekday,
    this.time,
    this.priority = Priority.none,
    this.category,
    this.subtasks = const [],
    this.repeat,
    this.reminderMinutesBefore,
  });

  final String title;
  final String? notes;

  /// Days from today (0 = today). Ignored when [weekday] is set.
  final int? dayOffset;

  /// DateTime.monday .. DateTime.sunday: the next such day, today included.
  final int? weekday;

  /// "HH:MM" (24 h). Without it the task is date-only.
  final String? time;
  final Priority priority;

  /// Name of one of the user's categories; no match = no category.
  final String? category;
  final List<String> subtasks;
  final RepeatRule? repeat;
  final int? reminderMinutesBefore;
}

class TaskTemplate {
  const TaskTemplate({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.tasks,
    this.color = 0xFF3F51B5,
  });

  final String id;
  final String name;
  final String description;
  final IconData icon;
  final List<TemplateTask> tasks;

  /// ARGB colour of the template's banner in the gallery.
  final int color;
}

/// The first [weekday] on or after [from].
DateTime nextWeekday(DateTime from, int weekday) {
  final add = (weekday - from.weekday + 7) % 7;
  return DateTime(from.year, from.month, from.day + add);
}

/// Drafts for the review screen. Nothing is created until the user confirms.
List<TaskDraft> templateToDrafts(
  TaskTemplate template,
  List<Category> categories, {
  required DateTime today,
}) {
  final day0 = DateTime(today.year, today.month, today.day);
  final byName = {
    for (final c in categories) c.name.trim().toLowerCase(): c.id,
  };

  return [
    for (final t in template.tasks)
      () {
        DateTime? due;
        if (t.weekday != null) {
          due = nextWeekday(day0, t.weekday!);
        } else if (t.dayOffset != null) {
          due = DateTime(day0.year, day0.month, day0.day + t.dayOffset!);
        }
        final hasTime = due != null && t.time != null;
        if (hasTime) {
          final parts = t.time!.split(':').map(int.parse).toList();
          due = DateTime(due.year, due.month, due.day, parts[0], parts[1]);
        }
        return TaskDraft(
          title: t.title,
          notes: t.notes,
          categoryId: t.category == null
              ? null
              : byName[t.category!.toLowerCase()],
          priority: t.priority,
          dueAt: due,
          hasDueTime: hasTime,
          repeat: due == null ? null : t.repeat,
          reminderOffsets: due != null && t.reminderMinutesBefore != null
              ? [t.reminderMinutesBefore!]
              : const [],
          subtaskTitles: t.subtasks,
        );
      }(),
  ];
}

const _daily = RepeatRule(frequency: RepeatFrequency.daily);
RepeatRule _weekly(Set<int> days) =>
    RepeatRule(frequency: RepeatFrequency.weekly, weekdays: days);

final List<TaskTemplate> builtInTemplates = [
  TaskTemplate(
    id: 'work',
    color: 0xFFEF6C00,
    name: 'Work',
    description: 'A weekly rhythm: plan, clear the inbox, report.',
    icon: IconData(0xe6f2, fontFamily: 'MaterialIcons'), // work_outline
    tasks: [
      TemplateTask(
        'Plan the week',
        weekday: DateTime.monday,
        time: '09:00',
        priority: Priority.medium,
        category: 'Work',
        subtasks: [
          'Review last week',
          'List the top 3 priorities',
          'Block focus time',
        ],
        repeat: _weekly({DateTime.monday}),
        reminderMinutesBefore: 10,
      ),
      const TemplateTask(
        'Clear the inbox',
        dayOffset: 0,
        time: '16:30',
        priority: Priority.low,
        category: 'Work',
        repeat: _daily,
      ),
      TemplateTask(
        'Write the weekly report',
        notes: 'Wins, blockers, plan for next week.',
        weekday: DateTime.friday,
        time: '15:00',
        category: 'Work',
        repeat: _weekly({DateTime.friday}),
        reminderMinutesBefore: 30,
      ),
      const TemplateTask(
        'Review monthly goals',
        dayOffset: 14,
        category: 'Work',
        repeat: RepeatRule(frequency: RepeatFrequency.monthly),
      ),
      const TemplateTask(
        'Follow up on open items',
        dayOffset: 2,
        priority: Priority.medium,
        category: 'Work',
      ),
    ],
  ),
  TaskTemplate(
    id: 'study',
    color: 0xFF2E7D32,
    name: 'Study',
    description: 'Daily sessions, a weekly review and a practice test.',
    icon: IconData(0xe559, fontFamily: 'MaterialIcons'), // school_outlined
    tasks: [
      const TemplateTask(
        'Study session',
        dayOffset: 0,
        time: '18:00',
        priority: Priority.medium,
        category: 'Study',
        subtasks: ['Read the material', 'Make short notes', 'Test yourself'],
        repeat: _daily,
        reminderMinutesBefore: 15,
      ),
      TemplateTask(
        'Review this week\'s notes',
        weekday: DateTime.sunday,
        time: '17:00',
        category: 'Study',
        repeat: _weekly({DateTime.sunday}),
      ),
      TemplateTask(
        'Do a practice test',
        weekday: DateTime.saturday,
        time: '10:00',
        priority: Priority.high,
        category: 'Study',
        repeat: _weekly({DateTime.saturday}),
      ),
      const TemplateTask(
        'Plan the exam schedule',
        dayOffset: 1,
        priority: Priority.high,
        category: 'Study',
        subtasks: ['List the exam dates', 'Split topics across the days left'],
      ),
      const TemplateTask(
        'Prepare questions for the teacher',
        dayOffset: 3,
        category: 'Study',
      ),
    ],
  ),
  TaskTemplate(
    id: 'fitness',
    color: 0xFFC62828,
    name: 'Fitness',
    description: 'Three workouts a week, a daily walk, weekly meal prep.',
    icon: IconData(0xe28d, fontFamily: 'MaterialIcons'), // fitness_center
    tasks: [
      TemplateTask(
        'Workout',
        weekday: DateTime.monday,
        time: '07:00',
        priority: Priority.medium,
        category: 'Personal',
        subtasks: ['Warm up', 'Main set', 'Cool down and stretch'],
        repeat: _weekly({DateTime.monday, DateTime.wednesday, DateTime.friday}),
        reminderMinutesBefore: 30,
      ),
      const TemplateTask(
        'Walk for 20 minutes',
        dayOffset: 0,
        time: '19:00',
        category: 'Personal',
        repeat: _daily,
      ),
      TemplateTask(
        'Meal prep',
        weekday: DateTime.sunday,
        time: '16:00',
        category: 'Personal',
        repeat: _weekly({DateTime.sunday}),
      ),
      const TemplateTask(
        'Stretch before bed',
        dayOffset: 0,
        time: '22:00',
        priority: Priority.low,
        category: 'Personal',
        repeat: _daily,
      ),
    ],
  ),
  TaskTemplate(
    id: 'travel',
    color: 0xFF1565C0,
    name: 'Travel',
    description: 'From documents to packing, spread over the weeks before.',
    icon: IconData(0xe539, fontFamily: 'MaterialIcons'), // flight_takeoff
    tasks: [
      const TemplateTask(
        'Check passport and visa',
        dayOffset: 0,
        priority: Priority.high,
        category: 'Personal',
        notes: 'Passports often need 6 months of validity.',
      ),
      const TemplateTask(
        'Book transport and stay',
        dayOffset: 1,
        priority: Priority.high,
        category: 'Personal',
      ),
      const TemplateTask(
        'Buy travel insurance',
        dayOffset: 4,
        category: 'Personal',
      ),
      const TemplateTask(
        'Plan the itinerary',
        dayOffset: 6,
        category: 'Personal',
      ),
      const TemplateTask(
        'Get local currency and tell the bank',
        dayOffset: 9,
        category: 'Personal',
      ),
      const TemplateTask(
        'Pack',
        dayOffset: 11,
        priority: Priority.medium,
        category: 'Personal',
        subtasks: [
          'Clothes',
          'Toiletries',
          'Chargers and adapters',
          'Documents',
          'Medicines',
        ],
      ),
      const TemplateTask(
        'Check in online',
        dayOffset: 13,
        time: '08:00',
        category: 'Personal',
        reminderMinutesBefore: 60,
      ),
    ],
  ),
  TaskTemplate(
    id: 'birthdays',
    color: 0xFFC2185B,
    name: 'Birthdays',
    description: 'Never forget one: a yearly reminder plus gift steps.',
    icon: IconData(0xe0d0, fontFamily: 'MaterialIcons'), // cake_outlined
    tasks: [
      const TemplateTask(
        'Birthday: (name)',
        notes: 'Edit the name and the date, then it repeats every year.',
        dayOffset: 14,
        category: 'Personal',
        repeat: RepeatRule(frequency: RepeatFrequency.yearly),
        reminderMinutesBefore: 1440,
      ),
      const TemplateTask(
        'Buy a gift for (name)',
        dayOffset: 10,
        category: 'Personal',
        subtasks: [
          'Pick an idea',
          'Buy or order it',
          'Wrap it or write a card',
        ],
      ),
      const TemplateTask(
        'Send birthday wishes to (name)',
        dayOffset: 14,
        time: '09:00',
        category: 'Personal',
        reminderMinutesBefore: 0,
      ),
    ],
  ),
  TaskTemplate(
    id: 'wishlist',
    color: 0xFF6A1B9A,
    name: 'Wishlist',
    description: 'Things you want, without dates. Add links and prices.',
    icon: IconData(0xe87e, fontFamily: 'MaterialIcons'), // favorite_border
    tasks: [
      const TemplateTask(
        'A book to read',
        notes: 'Add the title or link here.',
        category: 'Personal',
      ),
      const TemplateTask(
        'Something for home',
        notes: 'Add the link or price here.',
        category: 'Personal',
      ),
      const TemplateTask(
        'A course to learn',
        notes: 'Add the link or price here.',
        category: 'Personal',
      ),
      const TemplateTask(
        'A weekend trip',
        notes: 'Where and roughly when?',
        category: 'Personal',
      ),
    ],
  ),
];
