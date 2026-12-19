import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Renders a style to an image without a map on screen, for example for
/// map thumbnails in a list or a map in a PDF.
///
/// Each call creates a map of its own that is never shown, renders one
/// image once the style and every tile, glyph and image that the image
/// needs have loaded, and releases the map again. Requests follow
/// [MapLibreNetwork], and loaded resources go to the cache that every map
/// shares.
///
/// ```dart
/// final png = await MapSnapshotter.takeSnapshot(
///   style: .url(styleUrl),
///   size: const Size(300, 200),
///   camera: .position(center: Geographic(lon: 9.17, lat: 47.68), zoom: 12),
/// );
/// ```
///
/// To capture a map that is on screen, use [MapController.takeSnapshot]
/// instead.
///
/// {@category Basic}
abstract final class MapSnapshotter {
  /// Renders [style] at [size] and [camera], encoded as a PNG image.
  ///
  /// [size] is in logical pixels, rounded to whole ones, and the image is
  /// that size multiplied by [pixelRatio], in whole pixels. [pixelRatio]
  /// must be greater than zero and defaults to the device pixel ratio, so
  /// the image has the resolution of the screen. The image can't be larger
  /// than the GPU's textures allow, 4096 pixels on some older Android
  /// devices.
  ///
  /// [camera] is where the map looks. It can also fit bounds, points or a
  /// geometry into the image. Without one, the image shows the camera of
  /// the style. Labels use the forms of [textLanguage] where the fonts have
  /// them, by default those of the platform's locale. Unlike [MapLibreMap],
  /// which prefers the app's `Localizations` locale, the snapshotter has no
  /// `BuildContext` to read one from.
  ///
  /// The image waits for every resource that it needs, at most [timeout],
  /// which must be greater than zero.
  ///
  /// Throws a [MapSnapshotException] when the style fails to load, also
  /// for invalid JSON or a missing asset, when the image fails to render or
  /// doesn't finish within [timeout], and an [ArgumentError] for an empty or
  /// infinite [size]. Tiles, glyphs and images that fail to load are left
  /// out of the image.
  static Future<Uint8List> takeSnapshot({
    required MapStyle style,
    required Size size,
    CameraUpdate? camera,
    double? pixelRatio,
    Locale? textLanguage,
    Duration timeout = const Duration(seconds: 30),
  }) {
    if (size.isEmpty || !size.isFinite) {
      throw ArgumentError.value(size, 'size', 'must be finite and not empty');
    }
    if (pixelRatio != null && !(pixelRatio > 0 && pixelRatio.isFinite)) {
      throw ArgumentError.value(
        pixelRatio,
        'pixelRatio',
        'must be finite and greater than zero',
      );
    }
    if (timeout <= Duration.zero) {
      throw ArgumentError.value(
        timeout,
        'timeout',
        'must be greater than zero',
      );
    }
    final dispatcher = PlatformDispatcher.instance;
    return MapLibrePlatform.instance.takeMapSnapshot(
      style: style,
      size: size,
      camera: camera,
      pixelRatio: pixelRatio ?? dispatcher.implicitView?.devicePixelRatio ?? 1,
      textLanguage: textLanguage ?? dispatcher.locale,
      timeout: timeout,
    );
  }
}

/// A [MapSnapshotter] image that failed, because the style failed to load,
/// the image failed to render, or it didn't finish in time.
///
/// {@category Basic}
@immutable
final class MapSnapshotException implements Exception {
  /// Creates the failure of a [MapSnapshotter] image, described by
  /// [message].
  const MapSnapshotException(this.message);

  /// What failed.
  final String message;

  @override
  String toString() => 'MapSnapshotException: $message';
}
