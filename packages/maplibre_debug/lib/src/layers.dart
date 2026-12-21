import 'package:flutter/painting.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/src/debug_overlays_plugin.dart';

/// Draws the boxes and circles that label placement tested for the labels
/// and icons of the map: [placedColor] where they placed and
/// [collidedColor] where they collided with another label.
///
/// The layer takes no source. Placement records its shapes only while a
/// map draws such a layer. Needs the [DebugOverlaysPlugin].
final class CollisionBoxesStyleLayer extends PluginStyleLayer {
  /// Creates a layer that is not on a map yet.
  CollisionBoxesStyleLayer({
    required super.id,
    super.minZoom,
    super.maxZoom,
    super.visible,
    Expression<Color>? placedColor,
    Expression<Color>? collidedColor,
    Expression<num>? width,
  }) {
    this.placedColor = placedColor;
    this.collidedColor = collidedColor;
    this.width = width;
  }

  /// Reads a layer from the JSON of a style layer.
  CollisionBoxesStyleLayer.fromJson(super.json) : super.fromJson();

  /// The `type` of the layer in a style.
  static const layerType = 'org.maplibre.collision-boxes';

  @override
  String get type => layerType;

  /// The color of the shapes of placed labels.
  ///
  /// Defaults to blue at half opacity.
  Expression<Color> get placedColor => property(
    'collision-boxes-placed-color',
    const Literal(Color(0x800000FF)),
  );

  set placedColor(Expression<Color>? value) =>
      setProperty('collision-boxes-placed-color', value);

  /// The color of the shapes of labels that collided and are hidden.
  ///
  /// Defaults to red at half opacity.
  Expression<Color> get collidedColor => property(
    'collision-boxes-collided-color',
    const Literal(Color(0x80FF0000)),
  );

  set collidedColor(Expression<Color>? value) =>
      setProperty('collision-boxes-collided-color', value);

  /// The width of the outlines, in logical pixels.
  ///
  /// Defaults to 1.
  Expression<num> get width =>
      property('collision-boxes-width', const Literal(1));

  set width(Expression<num>? value) =>
      setProperty('collision-boxes-width', value);
}

/// Draws the edges of the tiles that the source [sourceId] renders, with
/// the `z/x/y` of each tile at its top left corner.
///
/// The source can be of any type. Needs the [DebugOverlaysPlugin].
final class TileBoundariesStyleLayer extends PluginStyleLayer {
  /// Creates a layer on the source [sourceId] that is not on a map yet.
  TileBoundariesStyleLayer({
    required super.id,
    required String super.sourceId,
    super.minZoom,
    super.maxZoom,
    super.visible,
    Expression<Color>? color,
    Expression<num>? width,
    Expression<Color>? labelColor,
    Expression<Color>? labelBackgroundColor,
  }) {
    this.color = color;
    this.width = width;
    this.labelColor = labelColor;
    this.labelBackgroundColor = labelBackgroundColor;
  }

  /// Reads a layer from the JSON of a style layer.
  TileBoundariesStyleLayer.fromJson(super.json) : super.fromJson();

  /// The `type` of the layer in a style.
  static const layerType = 'org.maplibre.tile-boundaries';

  @override
  String get type => layerType;

  /// The color of the tile edges.
  ///
  /// Defaults to red.
  Expression<Color> get color =>
      property('tile-boundaries-color', const Literal(Color(0xFFFF0000)));

  set color(Expression<Color>? value) =>
      setProperty('tile-boundaries-color', value);

  /// The width of the tile edges, in logical pixels.
  ///
  /// Defaults to 1.
  Expression<num> get width =>
      property('tile-boundaries-width', const Literal(1));

  set width(Expression<num>? value) =>
      setProperty('tile-boundaries-width', value);

  /// The color of the tile ids.
  ///
  /// Defaults to black.
  Expression<Color> get labelColor =>
      property('tile-boundaries-label-color', const Literal(Color(0xFF000000)));

  set labelColor(Expression<Color>? value) =>
      setProperty('tile-boundaries-label-color', value);

  /// The color behind the tile ids.
  ///
  /// Defaults to white at 75 % opacity.
  Expression<Color> get labelBackgroundColor => property(
    'tile-boundaries-label-background-color',
    const Literal(Color(0xBFFFFFFF)),
  );

  set labelBackgroundColor(Expression<Color>? value) =>
      setProperty('tile-boundaries-label-background-color', value);
}

/// A color of its own for each tile, from a hash of its `z/x/y`, with the
/// opacity [alpha] from 0 to 1 (1 if null).
///
/// Use it in a paint property of a layer to see which tile drew a feature,
/// for example as the `color` of a fill layer. Needs the
/// [DebugOverlaysPlugin].
Expression<Color> tileDebugColor({Expression<num>? alpha}) => Expression.raw([
  'org.maplibre.tile-debug-color',
  if (alpha != null) alpha.toJson(),
]);
