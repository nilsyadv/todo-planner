// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'money_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(moneyRepository)
final moneyRepositoryProvider = MoneyRepositoryProvider._();

final class MoneyRepositoryProvider
    extends
        $FunctionalProvider<MoneyRepository, MoneyRepository, MoneyRepository>
    with $Provider<MoneyRepository> {
  MoneyRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moneyRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moneyRepositoryHash();

  @$internal
  @override
  $ProviderElement<MoneyRepository> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MoneyRepository create(Ref ref) {
    return moneyRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MoneyRepository value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MoneyRepository>(value),
    );
  }
}

String _$moneyRepositoryHash() => r'118ff32f829191f798027dc4b406d7b8e26da96d';

@ProviderFor(moneyEntries)
final moneyEntriesProvider = MoneyEntriesProvider._();

final class MoneyEntriesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<MoneyEntry>>,
          List<MoneyEntry>,
          Stream<List<MoneyEntry>>
        >
    with $FutureModifier<List<MoneyEntry>>, $StreamProvider<List<MoneyEntry>> {
  MoneyEntriesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moneyEntriesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moneyEntriesHash();

  @$internal
  @override
  $StreamProviderElement<List<MoneyEntry>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<MoneyEntry>> create(Ref ref) {
    return moneyEntries(ref);
  }
}

String _$moneyEntriesHash() => r'badfd4644a99a615803d7cbc5260ce231580bcf4';

@ProviderFor(bills)
final billsProvider = BillsProvider._();

final class BillsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Bill>>,
          List<Bill>,
          Stream<List<Bill>>
        >
    with $FutureModifier<List<Bill>>, $StreamProvider<List<Bill>> {
  BillsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'billsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$billsHash();

  @$internal
  @override
  $StreamProviderElement<List<Bill>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Bill>> create(Ref ref) {
    return bills(ref);
  }
}

String _$billsHash() => r'f77921fc0fb42bbe0832038d996e7afb0f52c6de';

@ProviderFor(billPayments)
final billPaymentsProvider = BillPaymentsProvider._();

final class BillPaymentsProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<BillPayment>>,
          List<BillPayment>,
          Stream<List<BillPayment>>
        >
    with
        $FutureModifier<List<BillPayment>>,
        $StreamProvider<List<BillPayment>> {
  BillPaymentsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'billPaymentsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$billPaymentsHash();

  @$internal
  @override
  $StreamProviderElement<List<BillPayment>> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<BillPayment>> create(Ref ref) {
    return billPayments(ref);
  }
}

String _$billPaymentsHash() => r'96995f193a5b9a18c9106c9f18d549f43a5e1de4';

/// The month the Money page shows (first day of the month).

@ProviderFor(MoneyMonth)
final moneyMonthProvider = MoneyMonthProvider._();

/// The month the Money page shows (first day of the month).
final class MoneyMonthProvider extends $NotifierProvider<MoneyMonth, DateTime> {
  /// The month the Money page shows (first day of the month).
  MoneyMonthProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'moneyMonthProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$moneyMonthHash();

  @$internal
  @override
  MoneyMonth create() => MoneyMonth();

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(DateTime value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<DateTime>(value),
    );
  }
}

String _$moneyMonthHash() => r'c9d019fd2e883fb564d11caa9a9cc5ac2bb7239a';

/// The month the Money page shows (first day of the month).

abstract class _$MoneyMonth extends $Notifier<DateTime> {
  DateTime build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<DateTime, DateTime>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<DateTime, DateTime>,
              DateTime,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
