import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Groups the points of a [Layer] that are close together on the screen into
/// clusters, see [Layer.cluster].
///
/// The source of the layer clusters its points, see [GeoJsonCluster], and
/// the map draws each cluster as a circle with the number of its points on
/// top of the layer. The layer itself shows only the points that are not in
/// a cluster. A tap on a cluster zooms in until it breaks up, or calls
/// [onClick].
///
/// The style fields take expressions on the properties of a cluster,
/// `point_count`, `point_count_abbreviated` and the [properties], for
/// example to grow the circles with the number of points:
///
/// ```dart
/// MarkerLayer(
///   points: points,
///   icon: const .iconData(Icons.location_on),
///   cluster: LayerCluster(
///     circleRadius: Expression.step(
///       Expression.get('point_count').asNumber(),
///       const .literal(16),
///       {10: const .literal(20), 100: const .literal(26)},
///     ),
///   ),
/// )
/// ```
///
/// {@category Layers}
@immutable
class LayerCluster {
  /// Creates the clustering of a [Layer].
  const LayerCluster({
    this.radius = 50,
    this.maxZoom,
    this.minPoints = 2,
    this.properties = const {},
    this.circleColor = const .literal(Color(0xFF1E88E5)),
    this.circleRadius = const .literal(18),
    this.opacity = const .literal(1),
    this.circleStrokeColor = const .literal(Color(0xFFFFFFFF)),
    this.circleStrokeWidth = const .literal(2),
    this.textField = const .raw(['get', 'point_count_abbreviated']),
    this.textFont = const .literal([
      'Open Sans Regular',
      'Arial Unicode MS Regular',
    ]),
    this.textSize = const .literal(14),
    this.textColor = const .literal(Color(0xFFFFFFFF)),
    this.onClick,
  });

  /// Radius of each cluster, in pixels of a 512 pixel tile. Defaults to 50.
  ///
  /// The `radius` of `WidgetLayerCluster` is in logical pixels instead.
  final int radius;

  /// The zoom level up to which points are clustered, or null for one below
  /// the zoom level up to which the source keeps details.
  final double? maxZoom;

  /// The number of points that a cluster has at least. Defaults to 2.
  final int minPoints;

  /// Properties that clusters accumulate from their points, by name, which
  /// the style fields and [LayerClusterEvent.feature] can read.
  final Map<String, ClusterProperty> properties;

  /// The color of the circle of a cluster.
  final Expression<Color> circleColor;

  /// The radius of the circle of a cluster, in pixels. Defaults to 18.
  final Expression<num> circleRadius;

  /// The opacity of the whole cluster: its circle, the outline and the
  /// label, on top of the alpha of [circleColor], [circleStrokeColor] and
  /// [textColor]. Defaults to 1.
  final Expression<num> opacity;

  /// The color of the outline of the circle of a cluster. Defaults to white.
  final Expression<Color> circleStrokeColor;

  /// The width of the outline of the circle of a cluster, in pixels.
  /// Defaults to 2.
  final Expression<num> circleStrokeWidth;

  /// The label of a cluster, by default its abbreviated number of points,
  /// such as `12` or `3.5k`.
  final Expression<String> textField;

  /// The font stack of the label of a cluster.
  final Expression<List<String>> textFont;

  /// The font size of the label of a cluster, in pixels. Defaults to 14.
  final Expression<num> textSize;

  /// The color of the label of a cluster. Defaults to white.
  final Expression<Color> textColor;

  /// Called when the user taps or clicks a cluster, instead of zooming in to
  /// the zoom level where it breaks up.
  ///
  /// Read the points of the cluster with [MapController.getClusterLeaves]:
  ///
  /// ```dart
  /// onClick: (event) async {
  ///   final points = await controller.getClusterLeaves(
  ///     event.sourceId,
  ///     event.clusterId,
  ///     limit: event.pointCount,
  ///   );
  /// },
  /// ```
  ///
  /// It is not part of [==], like the callbacks of [Layer].
  final LayerClusterCallback? onClick;

  /// The cluster options of the source of the layer.
  GeoJsonCluster get source => GeoJsonCluster(
    radius: radius,
    maxZoom: maxZoom,
    minPoints: minPoints,
    properties: properties,
  );

  /// Creates the style layers that draw the clusters on the source
  /// [sourceId]: the circles with the id [circleId] and the labels above
  /// them with the id [textId], between [minZoom] and [maxZoom].
  List<StyleLayer> createStyleLayers({
    required String circleId,
    required String textId,
    required String sourceId,
    required double minZoom,
    required double maxZoom,
  }) {
    final filter = Expression.has('point_count');
    return [
      CircleStyleLayer(
        id: circleId,
        sourceId: sourceId,
        minZoom: minZoom,
        maxZoom: maxZoom,
        filter: filter,
        color: circleColor,
        radius: circleRadius,
        opacity: opacity,
        strokeColor: circleStrokeColor,
        strokeWidth: circleStrokeWidth,
        strokeOpacity: opacity,
      ),
      SymbolStyleLayer(
        id: textId,
        sourceId: sourceId,
        minZoom: minZoom,
        maxZoom: maxZoom,
        filter: filter,
        textField: textField,
        textFont: textFont,
        textSize: textSize,
        textColor: textColor,
        textOpacity: opacity,
        textAllowOverlap: const .literal(true),
        textIgnorePlacement: const .literal(true),
      ),
    ];
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerCluster &&
          source == other.source &&
          circleColor == other.circleColor &&
          circleRadius == other.circleRadius &&
          opacity == other.opacity &&
          circleStrokeColor == other.circleStrokeColor &&
          circleStrokeWidth == other.circleStrokeWidth &&
          textField == other.textField &&
          textFont == other.textFont &&
          textSize == other.textSize &&
          textColor == other.textColor;

  @override
  int get hashCode => Object.hash(
    source,
    circleColor,
    circleRadius,
    opacity,
    circleStrokeColor,
    circleStrokeWidth,
    textField,
    textFont,
    textSize,
    textColor,
  );
}

/// Called with a [LayerClusterEvent] when the user taps a cluster of a
/// [Layer], see [LayerCluster.onClick].
///
/// {@category Layers}
typedef LayerClusterCallback = void Function(LayerClusterEvent event);

/// The user tapped or clicked a cluster of a [Layer], see
/// [LayerCluster.onClick].
///
/// {@category Layers}
@immutable
class LayerClusterEvent {
  /// Creates a [LayerClusterEvent].
  const LayerClusterEvent({
    required this.sourceId,
    required this.clusterId,
    required this.pointCount,
    required this.center,
    required this.feature,
    required this.point,
    required this.screenPoint,
  });

  /// The id of the source of the layer, for [MapController.getClusterLeaves],
  /// [MapController.getClusterChildren] and
  /// [MapController.getClusterExpansionZoom].
  final String sourceId;

  /// The `cluster_id` of the cluster in the source [sourceId].
  final int clusterId;

  /// The number of points of the cluster.
  final int pointCount;

  /// Where the cluster is.
  final Geographic center;

  /// The cluster as the map rendered it, with the properties of
  /// [LayerCluster.properties].
  final RenderedFeature feature;

  /// Where the pointer is.
  final Geographic point;

  /// [point] in logical pixels of the map.
  final Offset screenPoint;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LayerClusterEvent &&
          sourceId == other.sourceId &&
          clusterId == other.clusterId &&
          pointCount == other.pointCount &&
          center == other.center &&
          feature == other.feature &&
          point == other.point &&
          screenPoint == other.screenPoint;

  @override
  int get hashCode => Object.hash(
    sourceId,
    clusterId,
    pointCount,
    center,
    feature,
    point,
    screenPoint,
  );

  @override
  String toString() =>
      'LayerClusterEvent(sourceId: $sourceId, clusterId: $clusterId, '
      'pointCount: $pointCount, center: $center)';
}
