import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/router/app_router.dart';
import '../../tasks/domain/task.dart';
import '../../tasks/presentation/providers/task_providers.dart';
import '../data/widget_actions.dart';
import '../data/widget_gateway.dart';
import '../domain/widget_payload.dart';

part 'widget_providers.g.dart';

@Riverpod(keepAlive: true)
WidgetGateway widgetGateway(Ref ref) => HomeWidgetGateway();

/// Keeps the home widget's data current and routes widget taps. Watched once
/// at the app root.
///
/// Pushes on every task change and when "today" rolls over. Checkbox taps are
/// handled separately in a background engine (widget_background.dart).
@Riverpod(keepAlive: true)
Future<void> widgetSync(Ref ref) async {
  final gateway = ref.watch(widgetGatewayProvider);
  final router = ref.watch(appRouterProvider);

  void push(List<Task>? tasks) {
    if (tasks == null) return;
    unawaited(gateway.push(buildTodayWidgetPayload(tasks, DateTime.now())));
  }

  ref.listen(
    allTasksProvider,
    (_, next) => push(next.value),
    fireImmediately: true,
  );
  ref.listen(todayProvider, (_, _) => push(ref.read(allTasksProvider).value));

  void go(Uri? uri) {
    final launch = parseWidgetLaunch(uri);
    if (launch == null) return;
    switch (launch.kind) {
      case WidgetLaunchKind.newTask:
        router.push('/tasks/new');
      case WidgetLaunchKind.task:
        router.push('/tasks/${launch.taskId}');
      case WidgetLaunchKind.open:
        break;
    }
  }

  final sub = gateway.clicks().listen(go);
  ref.onDispose(sub.cancel);

  final initial = await gateway.initialLaunchUri();
  if (initial != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) => go(initial));
  }
}
