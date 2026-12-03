import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../domain/widget_payload.dart';

/// Package name + class of the native provider (see TodayWidgetProvider.kt).
const todayWidgetProvider = 'id.personal.to_do_planner.TodayWidgetProvider';

const todayWidgetDataKey = 'today_tasks';

/// Everything the app needs from the platform's home widget. A seam so tests
/// do not need platform channels.
abstract interface class WidgetGateway {
  /// Stores [payload] for the native widget and asks it to redraw.
  Future<void> push(TodayWidgetPayload payload);

  /// The deep link the app was cold-started with from a widget tap, if any.
  Future<Uri?> initialLaunchUri();

  /// Widget taps while the app is running.
  Stream<Uri?> clicks();
}

/// Android only for now. iOS needs a WidgetKit extension (Xcode target) that
/// does not exist yet; calling the plugin there would throw.
class HomeWidgetGateway implements WidgetGateway {
  bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<void> push(TodayWidgetPayload payload) async {
    if (!_supported) return;
    try {
      await HomeWidget.saveWidgetData<String>(
        todayWidgetDataKey,
        payload.toJsonString(),
      );
      await HomeWidget.updateWidget(qualifiedAndroidName: todayWidgetProvider);
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
  }

  @override
  Future<Uri?> initialLaunchUri() async {
    if (!_supported) return null;
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } catch (_) {
      return null;
    }
  }

  @override
  Stream<Uri?> clicks() {
    if (!_supported) return const Stream.empty();
    return HomeWidget.widgetClicked.handleError((Object _) {});
  }
}
