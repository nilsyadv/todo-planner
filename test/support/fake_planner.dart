import 'dart:async';

import 'package:planner/features/planner/data/planner_api.dart';
import 'package:planner/features/planner/data/planner_settings_store.dart';
import 'package:planner/features/planner/data/speech_input.dart';
import 'package:planner/features/planner/domain/ai_plan.dart';
import 'package:planner/features/planner/domain/planner_exception.dart';
import 'package:planner/features/planner/domain/planner_settings.dart';

class MemoryPlannerSettingsStore implements PlannerSettingsStore {
  MemoryPlannerSettingsStore({
    this.settings = const PlannerSettings(),
    this.consent = false,
  });

  PlannerSettings settings;
  bool consent;
  int saves = 0;

  @override
  Future<PlannerSettings> load() async => settings;

  @override
  Future<void> save(PlannerSettings s) async {
    saves++;
    settings = s;
  }

  @override
  Future<bool> hasConsent() async => consent;

  @override
  Future<void> setConsent(bool value) async => consent = value;
}

class PlanCall {
  PlanCall(
    this.settings,
    this.text,
    this.today,
    this.timezone,
    this.categories,
  );

  final PlannerSettings settings;
  final String text;
  final DateTime today;
  final String timezone;
  final List<String> categories;
}

class FakePlannerApi implements PlannerApi {
  FakePlannerApi({this.result, this.error});

  AiPlan? result;
  PlannerException? error;
  final calls = <PlanCall>[];

  /// Complete it to let a pending call finish (to look at the loading state).
  Completer<void>? gate;

  @override
  Future<AiPlan> plan({
    required PlannerSettings settings,
    required String text,
    required DateTime today,
    required String timezone,
    required List<String> categories,
  }) async {
    calls.add(PlanCall(settings, text, today, timezone, categories));
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return result!;
  }
}

class FakeSpeechInput implements SpeechInput {
  bool available = true;
  int starts = 0;
  int stops = 0;
  void Function(String, bool)? _onText;
  void Function()? _onDone;

  @override
  Future<bool> start({
    required void Function(String text, bool isFinal) onText,
    required void Function() onDone,
  }) async {
    starts++;
    if (!available) return false;
    _onText = onText;
    _onDone = onDone;
    return true;
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  void say(String words, {bool isFinal = false}) =>
      _onText?.call(words, isFinal);
  void finish() => _onDone?.call();
}
