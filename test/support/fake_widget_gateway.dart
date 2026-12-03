import 'dart:async';

import 'package:planner/features/widget/data/widget_gateway.dart';
import 'package:planner/features/widget/domain/widget_payload.dart';

/// Records pushes and lets a test simulate widget taps.
class FakeWidgetGateway implements WidgetGateway {
  FakeWidgetGateway({this.initial});

  final List<TodayWidgetPayload> pushes = [];
  final _clicks = StreamController<Uri?>.broadcast();
  Uri? initial;

  TodayWidgetPayload get last => pushes.last;

  void tap(String uri) => _clicks.add(Uri.parse(uri));

  @override
  Future<void> push(TodayWidgetPayload payload) async => pushes.add(payload);

  @override
  Future<Uri?> initialLaunchUri() async => initial;

  @override
  Stream<Uri?> clicks() => _clicks.stream;
}
