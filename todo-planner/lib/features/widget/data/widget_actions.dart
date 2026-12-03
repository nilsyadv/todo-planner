import '../../tasks/domain/task_repository.dart';

/// URIs exchanged with the native widget (scheme://host/path?query):
///
/// - `planner://widget/complete?id=TASK&occ=MILLIS&rec=1&to=1`:
///   background tap on a checkbox. `to` is the wanted state (1 = done).
/// - `planner://widget/new`: open the app on "new task".
/// - `planner://widget/task?id=TASK`: open a task.
/// - `planner://widget/open`: just open the app.
const widgetScheme = 'planner';
const widgetHost = 'widget';

enum WidgetLaunchKind { newTask, task, open }

class WidgetLaunch {
  const WidgetLaunch(this.kind, [this.taskId]);

  final WidgetLaunchKind kind;
  final String? taskId;
}

bool _isWidgetUri(Uri? uri) =>
    uri != null && uri.scheme == widgetScheme && uri.host == widgetHost;

/// Where a widget tap should take the app. Null for anything else.
WidgetLaunch? parseWidgetLaunch(Uri? uri) {
  if (!_isWidgetUri(uri)) return null;
  switch (uri!.path) {
    case '/new':
      return const WidgetLaunch(WidgetLaunchKind.newTask);
    case '/task':
      final id = uri.queryParameters['id'];
      return id == null || id.isEmpty
          ? const WidgetLaunch(WidgetLaunchKind.open)
          : WidgetLaunch(WidgetLaunchKind.task, id);
    case '/open':
      return const WidgetLaunch(WidgetLaunchKind.open);
  }
  return null;
}

/// Runs a background widget action. Returns true if it changed data.
///
/// For a repeating task only the tapped occurrence changes; otherwise the
/// task is toggled.
Future<bool> handleWidgetComplete(Uri? uri, TaskRepository repo) async {
  if (!_isWidgetUri(uri) || uri!.path != '/complete') return false;
  final q = uri.queryParameters;
  final id = q['id'];
  if (id == null || id.isEmpty) return false;
  final done = q['to'] != '0';

  final occ = int.tryParse(q['occ'] ?? '');
  if (q['rec'] == '1' && occ != null) {
    final at = DateTime.fromMillisecondsSinceEpoch(occ);
    await (done
        ? repo.completeOccurrence(id, at)
        : repo.clearOccurrence(id, at));
  } else {
    await repo.setDone(id, done);
  }
  return true;
}
