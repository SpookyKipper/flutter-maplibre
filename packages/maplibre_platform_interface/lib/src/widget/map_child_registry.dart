import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// A mounted [MapChild], as the map sees it.
abstract interface class MapChildEntry {
  /// The current widget of the map child.
  MapChild get mapChild;
}

/// The [MapChild]s below a map. The map combines what they declare with
/// its own parameters.
class MapChildRegistry {
  /// Creates a registry that calls [onChanged] after the frame in which
  /// map children were added, removed or changed.
  MapChildRegistry(this.onChanged);

  /// Called once after a frame in which the map children changed. `structural`
  /// is false when only the layers or the order of map children changed, and true
  /// when map children came or went, or changed their callbacks or limits.
  final void Function({required bool structural}) onChanged;

  final _entries = <MapChildEntry>{};

  /// The registered map children, in no particular order.
  Set<MapChildEntry> get entries => _entries;

  var _scheduled = false;
  var _structural = false;
  var _disposed = false;

  /// Adds [entry], which was just mounted.
  void add(MapChildEntry entry) {
    if (_entries.add(entry)) _changed(structural: true);
  }

  /// Notes that the widget of [entry] changed: only its layers, unless
  /// [structural].
  void update(MapChildEntry entry, {required bool structural}) =>
      _changed(structural: structural);

  /// Has the map find the order of the map children again, as they may have
  /// moved in the tree without a change of their own.
  void checkOrder() => _changed(structural: false);

  /// Removes [entry], which is about to be unmounted.
  void remove(MapChildEntry entry) {
    if (_entries.remove(entry)) _changed(structural: true);
  }

  /// Stops reporting changes, as the map is gone.
  void dispose() => _disposed = true;

  void _changed({required bool structural}) {
    _structural |= structural;
    if (_scheduled || _disposed) return;
    _scheduled = true;
    // Map children change while the tree builds, where the map must not rebuild.
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _scheduled = false;
        final structural = _structural;
        _structural = false;
        if (!_disposed) onChanged(structural: structural);
      })
      ..ensureVisualUpdate();
  }
}

/// The render object of a [MapChild]. It fills the map, lays its child out
/// like a child of the map, and takes part in hit tests without taking the
/// hit, so that the map finds the map children under a pointer in the order that
/// Flutter hit-tests them: the topmost first, inner before outer.
class RenderMapChild extends RenderProxyBox {
  /// Creates the render object of [entry].
  RenderMapChild(this.entry);

  /// The map child that this render object belongs to.
  MapChildEntry entry;

  @override
  void performLayout() {
    final child = this.child;
    final constraints = this.constraints;
    child?.layout(constraints.loosen(), parentUsesSize: true);
    size = constraints.hasBoundedWidth && constraints.hasBoundedHeight
        ? constraints.biggest
        : constraints.constrain(child?.size ?? Size.zero);
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (!size.contains(position)) return false;
    final hit = hitTestChildren(result, position: position);
    // Takes part, but leaves the hit to the child, so the map below still
    // gets the pointer.
    result.add(BoxHitTestEntry(this, position));
    return hit;
  }
}

/// Builds a [RenderMapChild].
class MapChildRenderWidget extends SingleChildRenderObjectWidget {
  /// Creates the render widget of [entry].
  const MapChildRenderWidget({required this.entry, super.child, super.key});

  /// The map child.
  final MapChildEntry entry;

  @override
  RenderMapChild createRenderObject(BuildContext context) =>
      RenderMapChild(entry);

  @override
  void updateRenderObject(BuildContext context, RenderMapChild renderObject) {
    renderObject.entry = entry;
  }
}
