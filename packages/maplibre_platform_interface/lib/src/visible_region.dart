import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// The coordinates at the four corners of the map widget, see
/// [MapController.getVisibleRegion].
///
/// Unlike [MapController.getVisibleBounds], the corners follow a rotated or
/// pitched map: with a bearing, the region is a turned rectangle, and with a
/// pitch, the far edge is wider than the near one. Longitudes are wrapped
/// into ±180, so a region across the antimeridian has corners on both sides
/// of it.
///
/// {@category Basic}
@immutable
final class VisibleRegion {
  /// Creates a [VisibleRegion] from its corners.
  const VisibleRegion({
    required this.farLeft,
    required this.farRight,
    required this.nearLeft,
    required this.nearRight,
  });

  /// The coordinate at the top-left corner of the map widget.
  final Geographic farLeft;

  /// The coordinate at the top-right corner of the map widget.
  final Geographic farRight;

  /// The coordinate at the bottom-left corner of the map widget.
  final Geographic nearLeft;

  /// The coordinate at the bottom-right corner of the map widget.
  final Geographic nearRight;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is VisibleRegion &&
          farLeft == other.farLeft &&
          farRight == other.farRight &&
          nearLeft == other.nearLeft &&
          nearRight == other.nearRight;

  @override
  int get hashCode => Object.hash(farLeft, farRight, nearLeft, nearRight);

  @override
  String toString() =>
      'VisibleRegion(farLeft: $farLeft, farRight: $farRight, '
      'nearLeft: $nearLeft, nearRight: $nearRight)';
}
