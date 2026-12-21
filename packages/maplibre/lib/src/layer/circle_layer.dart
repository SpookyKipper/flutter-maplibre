import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// A [Point] layer.
///
/// ![Cable car turnarounds as circles](https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/annotations/annotations-circles.jpg)
///
/// {@category Layers}
@immutable
class CircleLayer extends Layer<Feature<Point>> {
  /// Create a new [CircleLayer] instance.
  const CircleLayer({
    required List<Feature<Point>> points,
    this.radius = const .literal(5),
    this.color = const .literal(Color(0xFF000000)),
    this.blur = const .literal(0),
    this.opacity = const .literal(1),
    this.strokeWidth = const .literal(0),
    this.strokeColor = const .literal(Color(0xFF000000)),
    this.strokeOpacity = const .literal(1),
    this.cluster,
    super.id,
    super.anchor,
    super.minZoom = 0,
    super.maxZoom = 24,
    super.draggable,
    super.onDragStart,
    super.onDrag,
    super.onDragEnd,
    super.onClick,
    super.onEnter,
    super.onLeave,
  }) : super(list: points);

  /// Circle radius in pixels. Defaults to 5px.
  final Expression<num> radius;

  /// The color of the circle. Defaults to black.
  final Expression<Color> color;

  /// Amount to blur the circle. 1 blurs the circle such that only the
  /// centerpoint is full opacity.
  final Expression<num> blur;

  /// The opacity at which the circle will be drawn, on top of the alpha of
  /// [color]. Defaults to 1.
  final Expression<num> opacity;

  /// The outline width
  final Expression<num> strokeWidth;

  /// The outline color
  final Expression<Color> strokeColor;

  /// The opacity of the circle's stroke, on top of the alpha of [strokeColor].
  /// Defaults to 1.
  final Expression<num> strokeOpacity;

  /// Groups the points that are close together on the screen into
  /// clusters, which show as circles with the number of their points.
  ///
  /// ```dart
  /// CircleLayer(
  ///   points: points,
  ///   cluster: const LayerCluster(radius: 40),
  /// )
  /// ```
  @override
  final LayerCluster? cluster;

  @override
  StyleLayer createStyleLayer({required String id, required String sourceId}) =>
      CircleStyleLayer(
        id: id,
        sourceId: sourceId,
        minZoom: minZoom,
        maxZoom: maxZoom,
        radius: radius,
        color: color,
        blur: blur,
        opacity: opacity,
        strokeWidth: strokeWidth,
        strokeColor: strokeColor,
        strokeOpacity: strokeOpacity,
      );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      super == other &&
          other is CircleLayer &&
          runtimeType == other.runtimeType &&
          radius == other.radius &&
          color == other.color &&
          blur == other.blur &&
          opacity == other.opacity &&
          strokeWidth == other.strokeWidth &&
          strokeColor == other.strokeColor &&
          strokeOpacity == other.strokeOpacity;

  @override
  int get hashCode => Object.hash(
    super.hashCode,
    radius,
    color,
    blur,
    opacity,
    strokeWidth,
    strokeColor,
    strokeOpacity,
  );
}
