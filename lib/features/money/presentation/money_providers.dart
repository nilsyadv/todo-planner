import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/providers/database_provider.dart';
import '../data/drift_money_repository.dart';
import '../domain/money.dart';

part 'money_providers.g.dart';

@Riverpod(keepAlive: true)
MoneyRepository moneyRepository(Ref ref) =>
    DriftMoneyRepository(ref.watch(appDatabaseProvider));

@riverpod
Stream<List<MoneyEntry>> moneyEntries(Ref ref) =>
    ref.watch(moneyRepositoryProvider).watchEntries();

@riverpod
Stream<List<Bill>> bills(Ref ref) =>
    ref.watch(moneyRepositoryProvider).watchBills();

@riverpod
Stream<List<BillPayment>> billPayments(Ref ref) =>
    ref.watch(moneyRepositoryProvider).watchPayments();

/// The month the Money page shows (first day of the month).
@Riverpod(keepAlive: true)
class MoneyMonth extends _$MoneyMonth {
  @override
  DateTime build() {
    final t = ref.watch(todayProvider);
    return DateTime(t.year, t.month);
  }

  void shift(int months) => state = DateTime(state.year, state.month + months);
  void reset() {
    final t = ref.read(todayProvider);
    state = DateTime(t.year, t.month);
  }
}
