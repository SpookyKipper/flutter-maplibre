import 'dart:ui' show Locale, Size;

import 'package:flutter/foundation.dart' show Uint8List;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// The interface that federated plugin implementations of MapLibre can
/// implement.
abstract class MapLibrePlatform extends PlatformInterface {
  /// Constructs a MapLibrePlatform.
  MapLibrePlatform() : super(token: _token);

  static final Object _token = Object();

  // A plugin can have a default implementation, as shown here, or `instance`
  // can be nullable, and the default instance can be null.
  static MapLibrePlatform _instance = _MapLibrePluginStub();

  /// The default instance of [MapLibrePlatform] to use.
  /// Platform-specific plugins should override this with their own
  /// implementation of [MapLibrePlatform].
  static MapLibrePlatform get instance => _instance;

  /// Platform-specific implementations should set this to their own
  /// platform-specific class that extends [MapLibrePlatform] when they
  /// register themselves.
  static set instance(MapLibrePlatform instance) {
    PlatformInterface.verify(instance, _token);
    _instance = instance;
  }

  /// Return a platform specific [MapLibreMapState] object.
  MapLibreMapState createWidgetState() =>
      throw UnsupportedError('MapLibre is not supported on this platform.');

  /// Loads the map library ahead of the first map, see
  /// [MapLibreMap.preload].
  Future<void> preload() async {}

  /// Return a platform specific [OfflineManager] object.
  Future<OfflineManager> createOfflineManager() => throw UnsupportedError(
    'MapLibre OfflineManager is not supported on this platform.',
  );

  /// Return whether offline manager is supported on the current platform.
  bool get offlineManagerIsSupported => false;

  /// Evaluates the style expression [json] with the given inputs, and
  /// returns the result as JSON: colors as `["rgba", r, g, b, a]`. The
  /// expression must result in a value of [type], unless it is null: for an
  /// [ExpressionType.array], of [itemCount] items (any number for 0) of
  /// [itemType] (any type for null). See [Expression.evaluate].
  Future<Object?> evaluateExpression(
    Object? json, {
    ExpressionType? type,
    ExpressionType? itemType,
    int itemCount = 0,
    double? zoom,
    CameraPosition? camera,
    Object? feature,
    Map<String, Object?> featureState = const {},
    Map<String, Object?> globalState = const {},
    double? progress,
    List<String> availableImages = const [],
  }) => throw UnsupportedError(
    'Evaluating expressions is not supported on this platform.',
  );

  /// Renders [style] at [size] (logical pixels), [pixelRatio] and [camera]
  /// to a PNG image, with labels in [textLanguage], giving up after
  /// [timeout], see [MapSnapshotter.takeSnapshot]. The arguments are
  /// checked and the defaults resolved already.
  Future<Uint8List> takeMapSnapshot({
    required MapStyle style,
    required Size size,
    required double pixelRatio,
    required Locale textLanguage,
    required Duration timeout,
    CameraUpdate? camera,
  }) => throw UnsupportedError(
    'Map snapshots are not supported on this platform.',
  );
}

/// The types of a style expression's result that
/// [MapLibrePlatform.evaluateExpression] checks.
enum ExpressionType {
  /// A number.
  number,

  /// A string.
  string,

  /// A boolean.
  boolean,

  /// A color.
  color,

  /// An array.
  array,
}

/// A stub implementation of the MapLibrePlatform interface.
///
/// This class is used when no actual platform implementation is provided so
/// that e.g. unit tests can still detect [offlineManagerIsSupported] without
/// causing errors.
class _MapLibrePluginStub extends MapLibrePlatform {}
