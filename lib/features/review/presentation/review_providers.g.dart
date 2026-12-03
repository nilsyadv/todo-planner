// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'review_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The review of the week starting on [weekStart] (a date-only Monday).

@ProviderFor(weeklyReview)
final weeklyReviewProvider = WeeklyReviewFamily._();

/// The review of the week starting on [weekStart] (a date-only Monday).

final class WeeklyReviewProvider
    extends
        $FunctionalProvider<
          AsyncValue<WeeklyReview>,
          WeeklyReview,
          FutureOr<WeeklyReview>
        >
    with $FutureModifier<WeeklyReview>, $FutureProvider<WeeklyReview> {
  /// The review of the week starting on [weekStart] (a date-only Monday).
  WeeklyReviewProvider._({
    required WeeklyReviewFamily super.from,
    required DateTime super.argument,
  }) : super(
         retry: null,
         name: r'weeklyReviewProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$weeklyReviewHash();

  @override
  String toString() {
    return r'weeklyReviewProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<WeeklyReview> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<WeeklyReview> create(Ref ref) {
    final argument = this.argument as DateTime;
    return weeklyReview(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is WeeklyReviewProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$weeklyReviewHash() => r'e615206469d991c26f9e3a30ac0135b135ae08e1';

/// The review of the week starting on [weekStart] (a date-only Monday).

final class WeeklyReviewFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<WeeklyReview>, DateTime> {
  WeeklyReviewFamily._()
    : super(
        retry: null,
        name: r'weeklyReviewProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// The review of the week starting on [weekStart] (a date-only Monday).

  WeeklyReviewProvider call(DateTime weekStart) =>
      WeeklyReviewProvider._(argument: weekStart, from: this);

  @override
  String toString() => r'weeklyReviewProvider';
}
