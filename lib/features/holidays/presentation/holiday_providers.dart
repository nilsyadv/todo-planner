import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/holiday_service.dart';
import '../domain/holiday.dart';

final holidayGatewayProvider = Provider<HolidayGateway>(
  (ref) => NagerHolidayGateway(),
);

/// Two-letter country of the phone's region; India when it cannot tell.
final holidayCountryProvider = Provider<String>((ref) {
  final c = ui.PlatformDispatcher.instance.locale.countryCode;
  return (c == null || c.length != 2) ? 'IN' : c.toUpperCase();
});

/// Holidays of [year], fetched from the internet every time the calendar
/// opens (auto-disposed), falling back to the last saved copy when offline.
final holidaysProvider = FutureProvider.autoDispose.family<List<Holiday>, int>((
  ref,
  year,
) async {
  final gateway = ref.watch(holidayGatewayProvider);
  final country = ref.watch(holidayCountryProvider);
  try {
    return await gateway.fetch(year, country);
  } catch (_) {
    return gateway.cached(year, country);
  }
});
