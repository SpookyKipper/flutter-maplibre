import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:maplibre_platform_interface/src/widget/inherited_model.dart';
import 'package:maplibre_platform_interface/src/widget/map_child_registry.dart';

/// Lets a widget in [MapLibreMap.children] add to the map what the app
/// declares with the parameters of [MapLibreMap]: layers, event callbacks
/// and limits on how the map moves.
///
/// Use it to keep a feature of a map screen, such as measuring a distance,
/// in a widget of its own, in an app or in a package. It is optional: any
/// widget in [MapLibreMap.children] can read the map with
/// [MapController.of] and draw over it, and needs a [MapChild] only to add
/// layers, callbacks or limits.
///
/// The map combines every [MapChild] below it with its own parameters:
///
/// - [layers] show above [MapLibreMap.layers], the layers of later map
///   children in the tree above those of earlier ones. They survive style
///   changes and report taps, drags and the mouse like
///   [MapLibreMap.layers].
/// - Taps, clicks, drags and mouse moves go to the map children at the
///   pointer first, the topmost first and inner map children before outer
///   ones, in the order that Flutter hit-tests widgets. Then they go to the
///   callbacks of [MapLibreMap]. A drag goes to the map children at its
///   start until it ends. Every callback gets the event: a map child can't
///   keep it from the others, but it can call `preventDefault` on
///   [MapEventDoubleClick] and [MapEventDragStart], which the callbacks
///   after it can read with `defaultPrevented`. The other events go to
///   every map child, in tree order, and then to [MapLibreMap].
/// - [movements] and [gestures] can only turn movements and gestures of the
///   user off: the gestures do what [MapOptions.movements],
///   [MapOptions.gestures] and every map child allow. Camera calls are not
///   limited.
///
/// A map child fills the map and lays out [child] at its top left, with at
/// most the size of the map.
/// Wrap it in a [Positioned] to receive the taps of only a part of the map.
/// It never takes a pointer itself, so the map below it still receives the
/// pointers that [child] lets through.
///
/// Removing the map child from the tree removes its layers and callbacks and
/// lifts its limits.
///
/// ```dart
/// class MeasureLine extends StatefulWidget {
///   const MeasureLine({super.key});
///
///   @override
///   State<MeasureLine> createState() => _MeasureLineState();
/// }
///
/// class _MeasureLineState extends State<MeasureLine> {
///   final _points = <Geographic>[];
///
///   @override
///   Widget build(BuildContext context) => MapChild(
///     onClick: (event) => setState(() => _points.add(event.point)),
///     layers: [
///       if (_points.length > 1)
///         PolylineLayer(
///           polylines: [Feature(geometry: LineString.from(_points))],
///         ),
///     ],
///   );
/// }
/// ```
///
/// {@category Basic}
@immutable
class MapChild extends StatefulWidget {
  /// Creates a map child of the map above it.
  const MapChild({
    this.layers = const [],
    this.movements = const MapMovements(),
    this.gestures = const MapGestures(),
    this.onStyleLoaded,
    this.onClick,
    this.onDoubleClick,
    this.onSecondaryClick,
    this.onLongClick,
    this.onDragStart,
    this.onDrag,
    this.onDragEnd,
    this.onPointerMove,
    this.onPointerLeave,
    this.onCameraMoveStart,
    this.onCameraMove,
    this.onCameraMoveEnd,
    this.onIdle,
    this.onError,
    this.onStyleImageMissing,
    this.onLoadingStarted,
    this.onLoadingFinished,
    this.onSourceChanged,
    this.onTile,
    this.onCameraNotch,
    this.onRenderFrame,
    this.onRenderMap,
    this.onGlyphs,
    this.onSprite,
    this.onRenderingChanged,
    this.onResize,
    this.child,
    super.key,
  });

  /// Layers that show above [MapLibreMap.layers], see [MapLibreMap.layers].
  final List<Layer> layers;

  /// The movements that the map child allows the gestures of the user. They
  /// only move the map the ways that [MapOptions.movements] and every
  /// map child allow, so a map child can stop the user from rotating the map
  /// while it is shown, for example. Camera calls such as
  /// [MapController.animateCamera] still move the map in every way.
  final MapMovements movements;

  /// The gestures that the map child allows, combined like [movements]. Each
  /// gesture keeps its options from [MapOptions.gestures].
  final MapGestures gestures;

  /// See [MapLibreMap.onStyleLoaded]. The map child is added once the map is
  /// created, so it only hears the styles that load later. The current one
  /// is [MapController.style].
  final StyleLoadedCallback? onStyleLoaded;

  /// See [MapLibreMap.onClick].
  final MapEventCallback<MapEventClick>? onClick;

  /// See [MapLibreMap.onDoubleClick]. The map waits for a returned [Future]
  /// before it calls the next callback.
  final FutureOr<void> Function(MapEventDoubleClick event)? onDoubleClick;

  /// See [MapLibreMap.onSecondaryClick].
  final MapEventCallback<MapEventSecondaryClick>? onSecondaryClick;

  /// See [MapLibreMap.onLongClick].
  final MapEventCallback<MapEventLongClick>? onLongClick;

  /// See [MapLibreMap.onDragStart]. The map waits for a returned [Future]
  /// before it calls the next callback.
  final FutureOr<void> Function(MapEventDragStart event)? onDragStart;

  /// See [MapLibreMap.onDrag].
  final MapEventCallback<MapEventDrag>? onDrag;

  /// See [MapLibreMap.onDragEnd].
  final MapEventCallback<MapEventDragEnd>? onDragEnd;

  /// See [MapLibreMap.onPointerMove].
  final MapEventCallback<MapEventPointerMove>? onPointerMove;

  /// See [MapLibreMap.onPointerLeave].
  final MapEventCallback<MapEventPointerLeave>? onPointerLeave;

  /// See [MapLibreMap.onCameraMoveStart].
  final MapEventCallback<MapEventCameraMoveStart>? onCameraMoveStart;

  /// See [MapLibreMap.onCameraMove].
  final MapEventCallback<MapEventCameraMove>? onCameraMove;

  /// See [MapLibreMap.onCameraMoveEnd].
  final MapEventCallback<MapEventCameraMoveEnd>? onCameraMoveEnd;

  /// See [MapLibreMap.onIdle].
  final MapEventCallback<MapEventIdle>? onIdle;

  /// See [MapLibreMap.onError].
  final MapEventCallback<MapEventError>? onError;

  /// See [MapLibreMap.onStyleImageMissing].
  final MapEventCallback<MapEventStyleImageMissing>? onStyleImageMissing;

  /// See [MapLibreMap.onLoadingStarted].
  final MapEventCallback<MapEventLoadingStarted>? onLoadingStarted;

  /// See [MapLibreMap.onLoadingFinished].
  final MapEventCallback<MapEventLoadingFinished>? onLoadingFinished;

  /// See [MapLibreMap.onSourceChanged].
  final MapEventCallback<MapEventSourceChanged>? onSourceChanged;

  /// See [MapLibreMap.onTile].
  final MapEventCallback<MapEventTile>? onTile;

  /// See [MapLibreMap.onCameraNotch].
  final MapEventCallback<MapEventCameraNotch>? onCameraNotch;

  /// See [MapLibreMap.onRenderFrame].
  final MapEventCallback<MapEventRenderFrame>? onRenderFrame;

  /// See [MapLibreMap.onRenderMap].
  final MapEventCallback<MapEventRenderMap>? onRenderMap;

  /// See [MapLibreMap.onGlyphs].
  final MapEventCallback<MapEventGlyphs>? onGlyphs;

  /// See [MapLibreMap.onSprite].
  final MapEventCallback<MapEventSprite>? onSprite;

  /// See [MapLibreMap.onRenderingChanged].
  final MapEventCallback<MapEventRenderingChanged>? onRenderingChanged;

  /// See [MapLibreMap.onResize].
  final MapEventCallback<MapEventResize>? onResize;

  /// A widget that the map child shows over the map, at its top left and at
  /// most as large as the map. Use a [Stack] to position several widgets.
  final Widget? child;

  @override
  State<MapChild> createState() => _MapChildState();
}

class _MapChildState extends State<MapChild> implements MapChildEntry {
  MapChildRegistry? _registry;

  @override
  MapChild get mapChild => widget;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final registry = MapLibreInheritedModel.maybeChildrenOf(context);
    if (identical(registry, _registry)) return;
    _registry?.remove(this);
    _registry = registry?..add(this);
  }

  @override
  void didUpdateWidget(covariant MapChild oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The map reads the callbacks from the current widget when it calls
    // them, so it only needs to know which ones are set.
    if (_shapeChanged(oldWidget, widget)) {
      _registry?.update(this, structural: true);
    } else if (!_sameLayers(oldWidget.layers, widget.layers)) {
      _registry?.update(this, structural: false);
    }
  }

  static bool _sameLayers(List<Layer> a, List<Layer> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  /// Whether [a] and [b] differ in what the map listens for or allows.
  static bool _shapeChanged(MapChild a, MapChild b) =>
      a.movements != b.movements ||
      a.gestures != b.gestures ||
      !listEquals(mapChildCallbacksSet(a), mapChildCallbacksSet(b));

  @override
  void activate() {
    super.activate();
    // Moved in the tree with a GlobalKey, possibly below another map.
    final registry = MapLibreInheritedModel.maybeChildrenOf(context);
    if (!identical(registry, _registry)) _registry?.remove(this);
    _registry = registry?..add(this);
  }

  @override
  void deactivate() {
    _registry?.remove(this);
    super.deactivate();
  }

  @override
  Widget build(BuildContext context) =>
      MapChildRenderWidget(entry: this, child: widget.child);
}

/// Which callbacks of [p] are set, one entry for every callback of
/// [MapChild]. The map only needs to know again when this changes.
@visibleForTesting
List<bool> mapChildCallbacksSet(MapChild p) => [
  p.onStyleLoaded != null,
  p.onClick != null,
  p.onDoubleClick != null,
  p.onSecondaryClick != null,
  p.onLongClick != null,
  p.onDragStart != null,
  p.onDrag != null,
  p.onDragEnd != null,
  p.onPointerMove != null,
  p.onPointerLeave != null,
  p.onCameraMoveStart != null,
  p.onCameraMove != null,
  p.onCameraMoveEnd != null,
  p.onIdle != null,
  p.onError != null,
  p.onStyleImageMissing != null,
  p.onLoadingStarted != null,
  p.onLoadingFinished != null,
  p.onSourceChanged != null,
  p.onTile != null,
  p.onCameraNotch != null,
  p.onRenderFrame != null,
  p.onRenderMap != null,
  p.onGlyphs != null,
  p.onSprite != null,
  p.onRenderingChanged != null,
  p.onResize != null,
];
