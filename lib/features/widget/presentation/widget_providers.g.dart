// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'widget_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(widgetGateway)
final widgetGatewayProvider = WidgetGatewayProvider._();

final class WidgetGatewayProvider
    extends $FunctionalProvider<WidgetGateway, WidgetGateway, WidgetGateway>
    with $Provider<WidgetGateway> {
  WidgetGatewayProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'widgetGatewayProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$widgetGatewayHash();

  @$internal
  @override
  $ProviderElement<WidgetGateway> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  WidgetGateway create(Ref ref) {
    return widgetGateway(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(WidgetGateway value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<WidgetGateway>(value),
    );
  }
}

String _$widgetGatewayHash() => r'90164568ead24457e316c1bf87765b4d57e7a205';

/// Keeps the home widget's data current and routes widget taps. Watched once
/// at the app root.
///
/// Pushes on every task change and when "today" rolls over. Checkbox taps are
/// handled separately in a background engine (widget_background.dart).

@ProviderFor(widgetSync)
final widgetSyncProvider = WidgetSyncProvider._();

/// Keeps the home widget's data current and routes widget taps. Watched once
/// at the app root.
///
/// Pushes on every task change and when "today" rolls over. Checkbox taps are
/// handled separately in a background engine (widget_background.dart).

final class WidgetSyncProvider
    extends $FunctionalProvider<AsyncValue<void>, void, FutureOr<void>>
    with $FutureModifier<void>, $FutureProvider<void> {
  /// Keeps the home widget's data current and routes widget taps. Watched once
  /// at the app root.
  ///
  /// Pushes on every task change and when "today" rolls over. Checkbox taps are
  /// handled separately in a background engine (widget_background.dart).
  WidgetSyncProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'widgetSyncProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$widgetSyncHash();

  @$internal
  @override
  $FutureProviderElement<void> $createElement($ProviderPointer pointer) =>
      $FutureProviderElement(pointer);

  @override
  FutureOr<void> create(Ref ref) {
    return widgetSync(ref);
  }
}

String _$widgetSyncHash() => r'53626051ae7a4378476d50da31d16c5191401f02';
