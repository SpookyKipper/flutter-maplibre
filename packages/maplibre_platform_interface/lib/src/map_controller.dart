import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:maplibre_platform_interface/src/widget/inherited_model.dart';

/// The [MapController] can be used to control, update and manipulate a
/// rendered [MapLibreMap].
///
/// {@category Basic}
abstract interface class MapController {
  /// Find the [MapController] of the closest [MapLibreMap] in the widget tree.
  /// Returns null if called outside of the [MapLibreMap.children].
  static MapController? maybeOf(BuildContext context) =>
      MapLibreInheritedModel.maybeMapControllerOf(context);

  /// Find the [MapController] of the closest [MapLibreMap] in the widget tree.
  /// Throws an [StateError] if called outside of the [MapLibreMap.children].
  static MapController of(BuildContext context) =>
      maybeOf(context) ??
      (throw StateError('Unable to find an instance of MapController'));

  /// Get the [MapOptions] from [MapLibreMap.options].
  MapOptions get options;

  /// Get the [StyleController] for the map. It returns null null if
  /// accessed before [MapLibreMap.onStyleLoaded] has been called.
  StyleController? get style;

  /// Convert a latitude/longitude coordinate to a screen location in logical
  /// pixels.
  Offset toScreenLocation(Geographic lngLat);

  /// Get the latitude/longitude coordinate for a screen location in logical
  /// pixels.
  Geographic toLngLat(Offset screenLocation);

  /// Convert a latitude/longitude coordinate to a screen location in logical
  /// pixels.
  List<Offset> toScreenLocations(List<Geographic> lngLats);

  /// Get the latitude/longitude coordinate for a screen location in logical
  /// pixels.
  List<Geographic> toLngLats(List<Offset> screenLocations);

  /// Whether the far side of the globe hides [lngLat] from the camera, as
  /// the map shows it. [toScreenLocation] still returns a screen location
  /// for it, where the map would draw it without the globe in front.
  ///
  /// Always false on a flat map. 3D terrain is not taken into account.
  bool isOccluded(Geographic lngLat);

  /// Convert latitude/longitude coordinates to points in the world square of
  /// the map's projection: (0, 0) is its top-left corner, (1, 1) its
  /// bottom-right corner, and y grows down. On a Mercator map, x stays in
  /// 0 to 1 for longitudes in ±180.
  ///
  /// Use it instead of Web Mercator math in Dart, which is wrong for other
  /// projections, see [StyleController.setProjection].
  List<Offset> toWorldPoints(List<Geographic> lngLats);

  /// Get the latitude/longitude coordinates for points in the world square
  /// of the map's projection, see [toWorldPoints].
  List<Geographic> toLngLatsFromWorldPoints(List<Offset> worldPoints);

  /// Moves the camera to [update] without an animation.
  ///
  /// It stops a running [animateCamera].
  Future<void> moveCamera(CameraUpdate update);

  /// Animates the camera to [update], see [CameraAnimation] for the kinds of
  /// animation.
  ///
  /// The returned future completes when the animation ends, with
  /// [CameraAnimationResult.cancelled] if a gesture, [stopCamera] or
  /// [moveCamera] stopped it.
  ///
  /// ```dart
  /// final result = await controller.animateCamera(
  ///   const CameraUpdate.position(center: munich, zoom: 12),
  ///   animation: const CameraAnimation.fly(),
  /// );
  /// ```
  Future<CameraAnimationResult> animateCamera(
    CameraUpdate update, {
    CameraAnimation animation = const CameraAnimation.ease(),
  });

  /// Stops a running [animateCamera], whose future then completes with
  /// [CameraAnimationResult.cancelled].
  Future<void> stopCamera();

  /// The camera that [update] would move the map to, without moving it.
  ///
  /// [CameraUpdatePosition.anchor] is not taken into account: the camera
  /// keeps the center of [update], or the current one.
  Future<CameraPosition> cameraFor(CameraUpdate update);

  /// The bounds that the map would show with the camera of [update], without
  /// moving the map; [getVisibleBounds] for the camera that [update] gives,
  /// also across the antimeridian and on a globe.
  ///
  /// On a flat map with pitch, the bounds end at the center of the camera
  /// instead of the far edge of the map.
  Future<GeoBox> visibleBoundsFor(CameraUpdate update);

  /// Get the current camera position on the map.
  CameraPosition getCamera();

  /// Get the current camera position on the map.
  CameraPosition? get camera;

  /// Whether the camera moves, between [MapLibreMap.onCameraMoveStart] and
  /// [MapLibreMap.onCameraMoveEnd]: by a gesture and its glide, by
  /// [animateCamera] or by the map itself.
  bool get isCameraMoving;

  /// Whether the map stopped rendering, because [MapLibreMap.paused] is set
  /// or the map is hidden. See [MapLibreMap.paused].
  bool get isRenderingPaused;

  /// Returns the distance spanned by one logical pixel at the specified
  /// latitude and current zoom level.
  ///
  /// The distance between pixels decreases as the latitude approaches the
  /// poles. This relationship parallels the relationship between longitudinal
  /// coordinates at different latitudes.
  double getMetersPerPixelAtLatitude(double latitude);

  /// Returns the height in meters above sea level of the 3D terrain at
  /// [lngLat], multiplied by the terrain's exaggeration, as the map shows it.
  /// Divide by the exaggeration of [StyleController.terrain] for the height
  /// above sea level.
  ///
  /// Returns null without [StyleController.terrain] and where the map shows
  /// no terrain, such as outside the view. The terrain is flat, 0, where its
  /// tiles have not loaded yet.
  double? getTerrainElevation(Geographic lngLat);

  /// Returns where true north points on the screen at [lngLat], or at the
  /// center of the camera without [lngLat]: the clockwise angle in degrees
  /// from up, from -180 to 180. It turns with the bearing and the roll of
  /// the camera and follows the projection, as the map shows it.
  ///
  /// Returns null where the map draws no north, such as on the far side of
  /// the globe.
  double? getNorthDirection([Geographic? lngLat]);

  /// The smallest bounding box that includes the visible part of the map:
  /// the whole map widget, the part behind [MapOptions.padding] included.
  ///
  /// A view across the antimeridian gives bounds whose east is less than
  /// their west, see [GeoBox.spansAntimeridian].
  ///
  /// With a bearing or pitch, the visible part is not an axis-aligned
  /// rectangle, and the box is larger than it; [getVisibleRegion] gives its
  /// corners. The box ends at the horizon of a pitched map and holds all of
  /// a globe that the map shows.
  GeoBox getVisibleBounds();

  /// The coordinates at the four corners of the map widget, the part behind
  /// [MapOptions.padding] included. Unlike [getVisibleBounds], they stay
  /// correct when the map is rotated or pitched.
  ///
  /// A corner that shows no map, such as the sky above the horizon of a
  /// pitched map or the space around a globe, moves to the nearest edge of
  /// the map: along its side of the widget, else along the top or bottom
  /// edge, else towards the center. The four corners then don't hold all of
  /// a globe that the map shows, see [getVisibleBounds].
  VisibleRegion getVisibleRegion();

  /// Whether the style and every resource of the current view have loaded.
  /// Unlike [MapLibreMap.onIdle], it doesn't wait for the camera and
  /// transitions to stop. False before the map is created.
  bool get isFullyLoaded;

  /// The features that the map draws in [geometry], topmost first.
  ///
  /// If [layerIds] is non-null, only features from those layers are
  /// returned; an empty list returns none. If [filter] is non-null, only
  /// features for which it is true are returned.
  ///
  /// A feature can appear more than once, for example if it crosses tile
  /// boundaries or more than one layer draws it.
  ///
  /// Returns an empty list if the map has been disposed.
  Future<List<RenderedFeature>> queryRenderedFeatures(
    QueryGeometry geometry, {
    List<String>? layerIds,
    Expression<bool>? filter,
  });

  /// The features of the source [sourceId] in the tiles that it loaded,
  /// including features that are hidden or outside the visible part of the
  /// map, but only while a visible layer uses the source.
  ///
  /// For a vector tile source, [sourceLayer] names the source layer to
  /// query, and is required. If [filter] is non-null, only features for which
  /// it is true are returned.
  ///
  /// A feature can appear more than once, for example if it crosses tile
  /// boundaries.
  ///
  /// Returns an empty list if the map has been disposed.
  Future<List<SourceFeature>> querySourceFeatures(
    String sourceId, {
    String? sourceLayer,
    Expression<bool>? filter,
  });

  /// The zoom level at which the cluster [clusterId] of the GeoJSON source
  /// [sourceId] breaks up into its children.
  ///
  /// [clusterId] is the `cluster_id` property of a cluster feature, see
  /// [GeoJsonCluster].
  ///
  /// Throws a [StateError] if the map has been disposed.
  Future<double> getClusterExpansionZoom(String sourceId, int clusterId);

  /// The clusters and points one zoom level below the cluster [clusterId] of
  /// the GeoJSON source [sourceId].
  ///
  /// Returns an empty list if the map has been disposed.
  Future<List<SourceFeature>> getClusterChildren(
    String sourceId,
    int clusterId,
  );

  /// The points of the cluster [clusterId] of the GeoJSON source [sourceId],
  /// [limit] of them after skipping [offset].
  ///
  /// Returns an empty list if the map has been disposed.
  Future<List<SourceFeature>> getClusterLeaves(
    String sourceId,
    int clusterId, {
    int limit = 10,
    int offset = 0,
  });

  /// Captures the map as it is shown, encoded as a PNG image.
  ///
  /// The image holds the map alone: the widgets of [MapLibreMap.children]
  /// are drawn over it and are not part of it. Its size is the size of the
  /// map in logical pixels, multiplied by [pixelRatio] and rounded up to
  /// whole pixels. [pixelRatio] must be greater than zero and defaults to
  /// the device pixel ratio, so a capture has the resolution of the screen.
  ///
  /// Use it to save the map on its own, and on web also to capture it from
  /// Flutter at all: the map draws outside the Flutter tree there, so a
  /// capture of that tree leaves it out.
  ///
  /// The map must have drawn a frame, which it has not right after it was
  /// created: wait for [MapLibreMap.onRenderFrame] before capturing from
  /// [MapLibreMap.onMapCreated] or [MapLibreMap.onStyleLoaded], or the
  /// capture shows an empty map. The capture holds the frame that the map
  /// last showed, or on web the frame that it draws next.
  ///
  /// Returns null while the map has no size, on web until the map is
  /// created, on every other platform until it has painted, once the map
  /// was disposed, and where the platform fails to encode the image.
  Future<Uint8List?> takeSnapshot({double? pixelRatio});
}
