import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../review/domain/weekly_review.dart' show formatFocus;
import 'focus_providers.dart';

/// On the task page: start a focus block for this task and see the time
/// already spent on it.
class TaskFocusCard extends ConsumerWidget {
  const TaskFocusCard({super.key, required this.taskId});

  final String taskId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final seconds = ref.watch(focusSecondsByTaskProvider).value?[taskId] ?? 0;
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        leading: const Icon(Icons.timer_outlined),
        title: const Text('Start a focus block'),
        subtitle: Text(
          seconds == 0
              ? 'Pomodoro timer for this task'
              : 'Focused so far: ${formatFocus(seconds)}',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push('/pomodoro?task=$taskId'),
      ),
    );
  }
}
