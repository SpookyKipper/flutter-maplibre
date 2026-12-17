import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre/maplibre.dart';

/// How a [WidgetLayer] groups its markers that are close together on the
/// screen into clusters, see [WidgetLayer.cluster].
///
/// The layer groups the markers again whenever the camera moves: starting
/// with the first marker of [WidgetLayer.markers], each marker that is not
/// in a cluster yet takes the markers within [radius] around it that aren't
/// either, if they are at least [minPoints] together. A cluster shows as the
/// widget of [builder] at the center of its markers, instead of them.
///
/// ```dart
/// WidgetLayer(
///   markers: markers,
///   cluster: WidgetLayerCluster(
///     builder: (context, cluster) => CircleAvatar(
///       child: Text('${cluster.count}'),
///     ),
///   ),
/// )
/// ```
///
/// {@category Layers}
@immutable
class WidgetLayerCluster {
  /// Creates the clustering of a [WidgetLayer].
  const WidgetLayerCluster({
    this.builder = _defaultBuilder,
    this.size = const Size.square(40),
    this.radius = 60,
    this.minPoints = 2,
    this.maxZoom,
    this.onClick,
  }) : assert(radius > 0, 'The radius must be positive.'),
       assert(minPoints >= 2, 'A cluster has at least 2 markers.');

  /// Builds the widget of a cluster, by default a blue circle with the number
  /// of its markers.
  final MarkerClusterBuilder builder;

  /// The size of the widget of [builder], which is centered on the cluster.
  /// The layer leaves out a cluster whose size lies outside of the map, like
  /// [Marker.size]. Defaults to 40 by 40.
  final Size size;

  /// How close markers are to be grouped, in logical pixels between their
  /// locations on the screen. Defaults to 60.
  ///
  /// [LayerCluster.radius] is in pixels of a 512 pixel tile instead.
  final double radius;

  /// The number of markers that a cluster has at least. Defaults to 2.
  final int minPoints;

  /// The zoom level from which every marker shows on its own, or null to
  /// group markers at every zoom level.
  final double? maxZoom;

  /// Called when the user taps a cluster, instead of moving the camera to
  /// show the markers of the cluster. A drag that starts on a cluster pans
  /// the map.
  final ValueChanged<MarkerCluster>? onClick;

  static Widget _defaultBuilder(BuildContext context, MarkerCluster cluster) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF1E88E5),
          shape: BoxShape.circle,
          border: Border.all(color: const Color(0xFFFFFFFF), width: 2),
        ),
        child: Center(
          child: Text(
            '${cluster.count}',
            style: const TextStyle(
              color: Color(0xFFFFFFFF),
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      );
}

/// Builds the widget of [cluster], see [WidgetLayerCluster.builder].
///
/// {@category Layers}
typedef MarkerClusterBuilder = Widget Function(
  BuildContext context,
  MarkerCluster cluster,
);

/// A group of [Marker]s of a [WidgetLayer] that are close together on the
/// screen, see [WidgetLayerCluster].
///
/// {@category Layers}
@immutable
class MarkerCluster {
  /// Creates a [MarkerCluster] of [markers], which must not be empty.
  MarkerCluster(this.markers)
    : assert(markers.isNotEmpty, 'A cluster has markers.'),
      bounds = _boundsOf(markers),
      point = _centerOf(markers);

  /// The markers of the cluster, in the order of [WidgetLayer.markers].
  final List<Marker> markers;

  /// The number of [markers].
  int get count => markers.length;

  /// The center of the locations of the [markers], where the cluster shows.
  final Geographic point;

  /// The box around the locations of the [markers]. A box across the
  /// antimeridian has an east less than its west, see
  /// [GeoBox.spansAntimeridian].
  final GeoBox bounds;

  /// The longitudes of [markers], unwrapped around the first one, so that
  /// markers on both sides of the antimeridian lie next to each other, as
  /// the map draws them.
  static List<double> _longitudes(List<Marker> markers) {
    final first = markers.first.point.lon;
    return [
      for (final Marker(:point) in markers)
        point.lon + 360 * ((first - point.lon) / 360).round(),
    ];
  }

  /// [lon] wrapped into -180 to 180.
  static double _wrap(double lon) =>
      lon >= -180 && lon <= 180 ? lon : (lon + 180) % 360 - 180;

  static GeoBox _boundsOf(List<Marker> markers) {
    final lons = _longitudes(markers);
    final lats = [for (final Marker(:point) in markers) point.lat];
    final west = lons.reduce(min);
    final east = lons.reduce(max);
    // Bounds across the antimeridian get an east less than their west.
    return GeoBox(
      west: east - west >= 360 ? -180 : _wrap(west),
      south: lats.reduce(min),
      east: east - west >= 360 ? 180 : _wrap(east),
      north: lats.reduce(max),
    );
  }

  static Geographic _centerOf(List<Marker> markers) {
    final lons = _longitudes(markers);
    var lat = 0.0;
    for (final Marker(:point) in markers) {
      lat += point.lat;
    }
    return Geographic(
      lon: _wrap(lons.reduce((a, b) => a + b) / markers.length),
      lat: lat / markers.length,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MarkerCluster && listEquals(markers, other.markers);

  @override
  int get hashCode => Object.hashAll(markers);

  @override
  String toString() => 'MarkerCluster(count: $count, point: $point)';
}

/// Groups the points at [offsets] on the screen, leaving out the null
/// ones, into clusters of at least [minPoints] points within [radius] of the
/// first point of each cluster, the one with the lowest index.
///
/// Returns the groups by the indices of their points, in ascending order,
/// in the order of their first point. A point that is in no cluster is a
/// group of its own.
List<List<int>> clusterOffsets(
  List<Offset?> offsets, {
  required double radius,
  required int minPoints,
}) {
  // A grid of cells as wide as the radius, so that the points within the
  // radius of a point are in its cell or the cells next to it.
  (int, int) cellOf(Offset offset) =>
      ((offset.dx / radius).floor(), (offset.dy / radius).floor());
  final grid = <(int, int), List<int>>{};
  for (final (index, offset) in offsets.indexed) {
    if (offset == null || !offset.isFinite) continue;
    grid.putIfAbsent(cellOf(offset), () => []).add(index);
  }
  final grouped = List.filled(offsets.length, false);
  final groups = <List<int>>[];
  final radiusSquared = radius * radius;
  for (final (index, offset) in offsets.indexed) {
    if (offset == null || !offset.isFinite || grouped[index]) continue;
    grouped[index] = true;
    final (x, y) = cellOf(offset);
    final group = [index];
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        for (final other in grid[(x + dx, y + dy)] ?? const <int>[]) {
          if (grouped[other]) continue;
          if ((offsets[other]! - offset).distanceSquared <= radiusSquared) {
            group.add(other);
          }
        }
      }
    }
    if (group.length < minPoints) {
      groups.add([index]);
      continue;
    }
    group.sort();
    for (final other in group) {
      grouped[other] = true;
    }
    groups.add(group);
  }
  return groups;
}
