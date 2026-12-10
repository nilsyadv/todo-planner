import 'package:planner/features/holidays/data/holiday_service.dart';
import 'package:planner/features/holidays/domain/holiday.dart';

/// Holidays without a network. [failing] = offline (falls back to [saved]).
class FakeHolidayGateway implements HolidayGateway {
  FakeHolidayGateway({
    this.live = const [],
    this.saved = const [],
    this.failing = false,
  });

  final List<Holiday> live;
  final List<Holiday> saved;
  final bool failing;
  int fetches = 0;

  @override
  Future<List<Holiday>> fetch(int year, String country) async {
    fetches++;
    if (failing) throw Exception('offline');
    return [
      for (final h in live)
        if (h.date.year == year) h,
    ];
  }

  @override
  Future<List<Holiday>> cached(int year, String country) async => [
    for (final h in saved)
      if (h.date.year == year) h,
  ];
}
