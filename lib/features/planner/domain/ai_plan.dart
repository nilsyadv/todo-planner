import '../../tasks/domain/recurrence.dart';
import '../../tasks/domain/task.dart';
import 'planner_exception.dart';

class AiRepeat {
  const AiRepeat({
    required this.frequency,
    this.interval = 1,
    this.weekdays = const {},
  });

  final RepeatFrequency frequency;
  final int interval;

  /// 1 = Monday .. 7 = Sunday.
  final Set<int> weekdays;
}

/// One suggested task, as the proxy returns it.
class AiTask {
  const AiTask({
    required this.title,
    this.notes,
    this.date,
    this.hour,
    this.minute,
    this.priority = Priority.none,
    this.category,
    this.subtasks = const [],
    this.repeat,
    this.reminderMinutesBefore,
  });

  final String title;
  final String? notes;

  /// Local date, time of day 00:00.
  final DateTime? date;
  final int? hour;
  final int? minute;
  final Priority priority;
  final String? category;
  final List<String> subtasks;
  final AiRepeat? repeat;
  final int? reminderMinutesBefore;

  bool get hasTime => hour != null && minute != null;
}

class AiPlan {
  const AiPlan({required this.tasks, this.summary});

  final List<AiTask> tasks;
  final String? summary;

  /// Reads the proxy's answer. The proxy already validates it; this checks
  /// again because the proxy address is configurable, so the app must not
  /// trust the shape of what comes back.
  factory AiPlan.fromJson(Object? json) {
    PlannerException bad() => const PlannerException(
      PlannerErrorKind.invalidResponse,
      'The answer from the planner was not in the expected format. '
      'Check that the proxy address points at the planner proxy.',
    );

    if (json is! Map<String, dynamic>) throw bad();
    final raw = json['tasks'];
    if (raw is! List) throw bad();

    final tasks = <AiTask>[];
    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;
      final title = _string(item['title'], 200);
      if (title == null) continue;

      final (h, m) = _time(item['time']);
      tasks.add(
        AiTask(
          title: title,
          notes: _string(item['notes'], 2000),
          date: _date(item['date']),
          hour: h,
          minute: m,
          priority: _priority(item['priority']),
          category: _string(item['category'], 60),
          subtasks: [
            if (item['subtasks'] is List)
              for (final s in item['subtasks'] as List)
                if (_string(s, 200) case final String t) t,
          ],
          repeat: _repeat(item['repeat']),
          reminderMinutesBefore: _reminder(item['reminderMinutesBefore']),
        ),
      );
      if (tasks.length >= 20) break;
    }
    if (tasks.isEmpty) throw bad();
    return AiPlan(tasks: tasks, summary: _string(json['summary'], 300));
  }

  static String? _string(Object? v, int max) {
    if (v is! String) return null;
    final t = v.trim();
    if (t.isEmpty) return null;
    return t.length > max ? t.substring(0, max) : t;
  }

  static DateTime? _date(Object? v) {
    if (v is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v)) {
      return null;
    }
    final p = v.split('-').map(int.parse).toList();
    final d = DateTime(p[0], p[1], p[2]);
    // DateTime rolls 2026-02-30 over to March: reject those.
    return d.year == p[0] && d.month == p[1] && d.day == p[2] ? d : null;
  }

  static (int?, int?) _time(Object? v) {
    if (v is! String) return (null, null);
    final m = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$').firstMatch(v);
    if (m == null) return (null, null);
    return (int.parse(m[1]!), int.parse(m[2]!));
  }

  static Priority _priority(Object? v) => switch (v) {
    'low' => Priority.low,
    'medium' => Priority.medium,
    'high' => Priority.high,
    _ => Priority.none,
  };

  static AiRepeat? _repeat(Object? v) {
    if (v is! Map<String, dynamic>) return null;
    final freq = switch (v['frequency']) {
      'daily' => RepeatFrequency.daily,
      'weekly' => RepeatFrequency.weekly,
      'monthly' => RepeatFrequency.monthly,
      'yearly' => RepeatFrequency.yearly,
      _ => null,
    };
    if (freq == null) return null;
    final interval = v['interval'];
    return AiRepeat(
      frequency: freq,
      interval: interval is int ? interval.clamp(1, 99) : 1,
      weekdays: {
        if (freq == RepeatFrequency.weekly && v['weekdays'] is List)
          for (final d in v['weekdays'] as List)
            if (d is int && d >= 1 && d <= 7) d,
      },
    );
  }

  static int? _reminder(Object? v) =>
      v is int && v >= 0 && v <= 10080 ? v : null;
}
