// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'task_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(taskRepository)
final taskRepositoryProvider = TaskRepositoryProvider._();

final class TaskRepositoryProvider
    extends $FunctionalProvider<TaskRepository, TaskRepository, TaskRepository>
    with $Provider<TaskRepository> {
  TaskRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskRepositoryHash();

  @$internal
  @override
  $ProviderElement<TaskRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  TaskRepository create(Ref ref) {
    return taskRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TaskRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TaskRepository>(value),
    );
  }
}

String _$taskRepositoryHash() => r'180ea9424224702ef31ea4469b163c2e750af6c4';

@ProviderFor(allTasks)
final allTasksProvider = AllTasksProvider._();

final class AllTasksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Task>>,
          List<Task>,
          Stream<List<Task>>
        >
    with $FutureModifier<List<Task>>, $StreamProvider<List<Task>> {
  AllTasksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'allTasksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$allTasksHash();

  @$internal
  @override
  $StreamProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Task>> create(Ref ref) {
    return allTasks(ref);
  }
}

String _$allTasksHash() => r'c8c701e552ee9e7bd0b4f2f76247df200a61fe75';

@ProviderFor(task)
final taskProvider = TaskFamily._();

final class TaskProvider
    extends $FunctionalProvider<AsyncValue<Task?>, Task?, Stream<Task?>>
    with $FutureModifier<Task?>, $StreamProvider<Task?> {
  TaskProvider._({
    required TaskFamily super.from,
    required String super.argument,
  }) : super(
         retry: null,
         name: r'taskProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$taskHash();

  @override
  String toString() {
    return r'taskProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $StreamProviderElement<Task?> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<Task?> create(Ref ref) {
    final argument = this.argument as String;
    return task(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is TaskProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$taskHash() => r'a5a9f0c1a47dfca1abadc1cd2dddefec8e3d1c9b';

final class TaskFamily extends $Family
    with $FunctionalFamilyOverride<Stream<Task?>, String> {
  TaskFamily._()
    : super(
        retry: null,
        name: r'taskProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  TaskProvider call(String id) => TaskProvider._(argument: id, from: this);

  @override
  String toString() => r'taskProvider';
}

@ProviderFor(TaskFilterController)
final taskFilterControllerProvider = TaskFilterControllerProvider._();

final class TaskFilterControllerProvider
    extends $NotifierProvider<TaskFilterController, TaskFilter> {
  TaskFilterControllerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'taskFilterControllerProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$taskFilterControllerHash();

  @$internal
  @override
  TaskFilterController create() => TaskFilterController();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(TaskFilter value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<TaskFilter>(value),
    );
  }
}

String _$taskFilterControllerHash() =>
    r'c1bcb14e740b1bda3a02737b08b4cf091442e532';

abstract class _$TaskFilterController extends $Notifier<TaskFilter> {
  TaskFilter build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<TaskFilter, TaskFilter>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<TaskFilter, TaskFilter>,
              TaskFilter,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The task open in the right-hand pane on a tablet (null = none).

@ProviderFor(SelectedTask)
final selectedTaskProvider = SelectedTaskProvider._();

/// The task open in the right-hand pane on a tablet (null = none).
final class SelectedTaskProvider
    extends $NotifierProvider<SelectedTask, String?> {
  /// The task open in the right-hand pane on a tablet (null = none).
  SelectedTaskProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'selectedTaskProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$selectedTaskHash();

  @$internal
  @override
  SelectedTask create() => SelectedTask();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(String? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<String?>(value),
    );
  }
}

String _$selectedTaskHash() => r'151aa0686bd0b9b65276bb375c5c55739eb02b9a';

/// The task open in the right-hand pane on a tablet (null = none).

abstract class _$SelectedTask extends $Notifier<String?> {
  String? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<String?, String?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<String?, String?>,
              String?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The day the home page lists. Null = today; tapping a day in the week strip
/// picks another one (the page stays where it is).

@ProviderFor(HomeDay)
final homeDayProvider = HomeDayProvider._();

/// The day the home page lists. Null = today; tapping a day in the week strip
/// picks another one (the page stays where it is).
final class HomeDayProvider extends $NotifierProvider<HomeDay, DateTime?> {
  /// The day the home page lists. Null = today; tapping a day in the week strip
  /// picks another one (the page stays where it is).
  HomeDayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeDayProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeDayHash();

  @$internal
  @override
  HomeDay create() => HomeDay();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime?>(value),
    );
  }
}

String _$homeDayHash() => r'1298bea7958ea4f860128d3970408973d43202a2';

/// The day the home page lists. Null = today; tapping a day in the week strip
/// picks another one (the page stays where it is).

abstract class _$HomeDay extends $Notifier<DateTime?> {
  DateTime? build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DateTime?, DateTime?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime?, DateTime?>,
              DateTime?,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}

/// The day shown on the home page.

@ProviderFor(homeDayResolved)
final homeDayResolvedProvider = HomeDayResolvedProvider._();

/// The day shown on the home page.

final class HomeDayResolvedProvider
    extends $FunctionalProvider<DateTime, DateTime, DateTime>
    with $Provider<DateTime> {
  /// The day shown on the home page.
  HomeDayResolvedProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeDayResolvedProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeDayResolvedHash();

  @$internal
  @override
  $ProviderElement<DateTime> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  DateTime create(Ref ref) {
    return homeDayResolved(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$homeDayResolvedHash() => r'899fdc36154486cef3722f9fde8cfac0e2ab6e7d';

/// What the home page may show: tasks that fall on the chosen day (a one-off
/// task due that day, that day's turn of a repeating one), plus tasks without
/// a date when the "No date" chip is on and the day is today. Other days are
/// in the week strip and the calendar.

@ProviderFor(homeTasks)
final homeTasksProvider = HomeTasksProvider._();

/// What the home page may show: tasks that fall on the chosen day (a one-off
/// task due that day, that day's turn of a repeating one), plus tasks without
/// a date when the "No date" chip is on and the day is today. Other days are
/// in the week strip and the calendar.

final class HomeTasksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Task>>,
          List<Task>,
          FutureOr<List<Task>>
        >
    with $FutureModifier<List<Task>>, $FutureProvider<List<Task>> {
  /// What the home page may show: tasks that fall on the chosen day (a one-off
  /// task due that day, that day's turn of a repeating one), plus tasks without
  /// a date when the "No date" chip is on and the day is today. Other days are
  /// in the week strip and the calendar.
  HomeTasksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'homeTasksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$homeTasksHash();

  @$internal
  @override
  $FutureProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Task>> create(Ref ref) {
    return homeTasks(ref);
  }
}

String _$homeTasksHash() => r'c71486bf56d68e4323623a16dfeef584b62413c5';

/// Filtered and sorted tasks for the list screen.

@ProviderFor(visibleTasks)
final visibleTasksProvider = VisibleTasksProvider._();

/// Filtered and sorted tasks for the list screen.

final class VisibleTasksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Task>>,
          List<Task>,
          FutureOr<List<Task>>
        >
    with $FutureModifier<List<Task>>, $FutureProvider<List<Task>> {
  /// Filtered and sorted tasks for the list screen.
  VisibleTasksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'visibleTasksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$visibleTasksHash();

  @$internal
  @override
  $FutureProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<List<Task>> create(Ref ref) {
    return visibleTasks(ref);
  }
}

String _$visibleTasksHash() => r'8c6b3bbafd4be7d285ed0a549485fcad8ca8e2da';
