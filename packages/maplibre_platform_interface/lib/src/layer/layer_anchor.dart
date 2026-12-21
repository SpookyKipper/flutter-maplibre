import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:maplibre_platform_interface/src/style/layers/style_layer.dart'
    show isTextLabelLayer;

/// Where a [Layer] of [MapLibreMap.layers] goes among the layers of the
/// style, see [Layer.anchor].
///
/// Layers with the same anchor draw in the order of [MapLibreMap.layers],
/// the first at the bottom.
///
/// {@category Layers}
@immutable
sealed class LayerAnchor {
  const LayerAnchor._();

  /// On top of every layer of the style. The default.
  const factory LayerAnchor.top() = LayerAnchorTop;

  /// Below every layer of the style, even its background.
  const factory LayerAnchor.bottom() = LayerAnchorBottom;

  /// Right below the style layer [layerId], for example below the labels of
  /// the style.
  const factory LayerAnchor.below(String layerId) = LayerAnchorBelow;

  /// Right above the style layer [layerId].
  const factory LayerAnchor.above(String layerId) = LayerAnchorAbove;

  /// Right below the lowest layer of the style that [test] accepts, or on
  /// top of every layer if it accepts none. Debug builds warn once when it
  /// accepts none.
  ///
  /// [test] can check the type, source or source layer of a layer, as ids
  /// differ from style to style. The layer is picked again whenever a style
  /// loads or the app adds, moves or removes a style layer, so one anchor
  /// fits every style, for example below the roads:
  ///
  /// ```dart
  /// anchor: .belowWhere(
  ///   (layer) =>
  ///       layer is LineStyleLayer && layer.sourceLayerId == 'transportation',
  /// ),
  /// ```
  ///
  /// [test] gets the layers of the style, not those of
  /// [MapLibreMap.layers]. It must be fast and free of side effects. Anchors
  /// with a [test] are equal only if their tests are, so a function
  /// expression written in `build` makes a new anchor on every rebuild,
  /// which still places the layers the same way.
  const factory LayerAnchor.belowWhere(StyleLayerTest test) =
      LayerAnchorBelowWhere;

  /// Right above the highest layer of the style that [test] accepts, or below
  /// every layer if it accepts none, which usually hides it under the
  /// style's background. See [LayerAnchor.belowWhere].
  const factory LayerAnchor.aboveWhere(StyleLayerTest test) =
      LayerAnchorAboveWhere;

  /// Right below the labels of the style, its lowest [SymbolStyleLayer] that
  /// draws text, or on top if the style has no labels. Symbol layers with
  /// icons only, such as one-way arrows between the roads, don't count. Lines, areas and heat maps here stay
  /// under the names of streets and places in every style.
  const factory LayerAnchor.belowLabels() = _LayerAnchorBelowLabels;
}

/// Whether a style layer is the one a [LayerAnchor.belowWhere] or
/// [LayerAnchor.aboveWhere] anchor picks.
///
/// {@category Layers}
typedef StyleLayerTest = bool Function(StyleLayer layer);

/// See [LayerAnchor.top].
///
/// {@category Layers}
final class LayerAnchorTop extends LayerAnchor {
  /// See [LayerAnchor.top].
  const LayerAnchorTop() : super._();

  @override
  bool operator ==(Object other) => other is LayerAnchorTop;

  @override
  int get hashCode => (LayerAnchorTop).hashCode;

  @override
  String toString() => 'LayerAnchor.top()';
}

/// See [LayerAnchor.bottom].
///
/// {@category Layers}
final class LayerAnchorBottom extends LayerAnchor {
  /// See [LayerAnchor.bottom].
  const LayerAnchorBottom() : super._();

  @override
  bool operator ==(Object other) => other is LayerAnchorBottom;

  @override
  int get hashCode => (LayerAnchorBottom).hashCode;

  @override
  String toString() => 'LayerAnchor.bottom()';
}

/// See [LayerAnchor.below].
///
/// {@category Layers}
final class LayerAnchorBelow extends LayerAnchor {
  /// See [LayerAnchor.below].
  const LayerAnchorBelow(this.layerId) : super._();

  /// The id of the style layer to go below.
  final String layerId;

  @override
  bool operator ==(Object other) =>
      other is LayerAnchorBelow && layerId == other.layerId;

  @override
  int get hashCode => Object.hash(LayerAnchorBelow, layerId);

  @override
  String toString() => 'LayerAnchor.below($layerId)';
}

/// See [LayerAnchor.above].
///
/// {@category Layers}
final class LayerAnchorAbove extends LayerAnchor {
  /// See [LayerAnchor.above].
  const LayerAnchorAbove(this.layerId) : super._();

  /// The id of the style layer to go above.
  final String layerId;

  @override
  bool operator ==(Object other) =>
      other is LayerAnchorAbove && layerId == other.layerId;

  @override
  int get hashCode => Object.hash(LayerAnchorAbove, layerId);

  @override
  String toString() => 'LayerAnchor.above($layerId)';
}

/// See [LayerAnchor.belowWhere].
///
/// {@category Layers}
final class LayerAnchorBelowWhere extends LayerAnchor {
  /// See [LayerAnchor.belowWhere].
  const LayerAnchorBelowWhere(this.test) : super._();

  /// Whether to go below a style layer, see [LayerAnchor.belowWhere].
  final StyleLayerTest test;

  @override
  bool operator ==(Object other) =>
      other is LayerAnchorBelowWhere && test == other.test;

  @override
  int get hashCode => Object.hash(LayerAnchorBelowWhere, test);

  @override
  String toString() => 'LayerAnchor.belowWhere($test)';
}

/// See [LayerAnchor.belowLabels].
final class _LayerAnchorBelowLabels extends LayerAnchorBelowWhere {
  const _LayerAnchorBelowLabels() : super(isTextLabelLayer);

  @override
  String toString() => 'LayerAnchor.belowLabels()';
}

/// See [LayerAnchor.aboveWhere].
///
/// {@category Layers}
final class LayerAnchorAboveWhere extends LayerAnchor {
  /// See [LayerAnchor.aboveWhere].
  const LayerAnchorAboveWhere(this.test) : super._();

  /// Whether to go above a style layer, see [LayerAnchor.aboveWhere].
  final StyleLayerTest test;

  @override
  bool operator ==(Object other) =>
      other is LayerAnchorAboveWhere && test == other.test;

  @override
  int get hashCode => Object.hash(LayerAnchorAboveWhere, test);

  @override
  String toString() => 'LayerAnchor.aboveWhere($test)';
}
