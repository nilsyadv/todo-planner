import 'dart:typed_data';

import 'package:planner/features/focus_blocking/domain/block_schedule.dart';
import 'package:planner/features/focus_blocking/domain/focus_block.dart';

class FakeFocusBlockGateway implements FocusBlockGateway {
  FocusBlockStatus statusValue = const FocusBlockStatus(
    usageAccess: true,
    overlay: true,
  );

  List<InstalledApp> apps = const [
    InstalledApp(package: 'com.instagram.android', label: 'Instagram'),
    InstalledApp(package: 'com.whatsapp', label: 'WhatsApp'),
    InstalledApp(package: 'com.example.zebra', label: 'Zebra Notes'),
    InstalledApp(package: 'com.example.alpha', label: 'Alpha Game'),
  ];

  final started = <({List<String> packages, DateTime? until, bool silence})>[];
  final opened = <String>[];
  int stops = 0;
  int bypass = 0;
  Object? startError;

  @override
  Future<FocusBlockStatus> status() async => statusValue;

  @override
  Future<void> openSettings(String kind) async => opened.add(kind);

  @override
  Future<List<InstalledApp>> installedApps() async => apps;

  @override
  Future<Uint8List?> appIcon(String package) async => null;

  @override
  Future<void> start({
    required List<String> packages,
    DateTime? until,
    required bool silence,
  }) async {
    final e = startError;
    if (e != null) throw e;
    started.add((packages: packages, until: until, silence: silence));
  }

  @override
  Future<void> stop() async => stops++;

  final scheduleCalls =
      <
        ({
          List<BlockSchedule> schedules,
          List<String> packages,
          bool silence,
          bool enabled,
        })
      >[];

  @override
  Future<void> setSchedules({
    required List<BlockSchedule> schedules,
    required List<String> packages,
    required bool silence,
    required bool enabled,
  }) async => scheduleCalls.add((
    schedules: schedules,
    packages: packages,
    silence: silence,
    enabled: enabled,
  ));

  @override
  Future<int> bypassCount() async => bypass;
}
