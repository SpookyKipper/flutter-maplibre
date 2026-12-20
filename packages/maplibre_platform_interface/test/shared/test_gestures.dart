import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Records how far the gestures of a [TestGestureDetector] moved the camera.
class TestGestureCamera {
  /// How far drags panned the map content.
  Offset panned = Offset.zero;

  /// Zoom levels that double taps added.
  double zoomed = 0;
}

/// A gesture detector for the shared map state in tests, with the contract
/// of [MapGestureHandlers]: taps, double taps, long presses and secondary
/// clicks report their events, a double tap zooms unless its event was
/// prevented, a drag reports its events and pans unless its start was
/// prevented, and holds the pan while the start's [Future] runs, and the
/// mouse reports its moves and leaving the map.
class TestGestureDetector extends StatefulWidget {
  /// Creates a test gesture detector.
  const TestGestureDetector({
    required this.handlers,
    required this.camera,
    required this.child,
    super.key,
  });

  /// The events to report and what the gestures may do.
  final MapGestureHandlers handlers;

  /// Records the camera changes.
  final TestGestureCamera camera;

  /// The platform widget.
  final Widget child;

  @override
  State<TestGestureDetector> createState() => _TestGestureDetectorState();
}

class _TestGestureDetectorState extends State<TestGestureDetector> {
  Offset? _down;
  Offset? _position;
  MapEventDragStart? _drag;
  Future<void>? _dragPending;
  Offset _held = Offset.zero;
  Offset? _doubleTap;
  MapEventDoubleClick? _doubleClick;
  Future<void>? _doubleClickPending;

  MapGestureHandlers get _handlers => widget.handlers;

  bool get _pans =>
      _handlers.gestures.mouseDrag != null && _handlers.movements.pan;

  bool get _zoomsOnDoubleTap =>
      _handlers.gestures.doubleTap != null && _handlers.movements.zoom;

  Future<void>? _pendingOf(FutureOr<void> result) =>
      result is Future<void> ? result.catchError((Object _) {}) : null;

  void _onPanStart(DragStartDetails details) {
    final down = _down ?? details.localPosition;
    _position = details.localPosition;
    _held = Offset.zero;
    _drag = null;
    _dragPending = null;
    if (!_handlers.reportsDrags) return;
    _handlers.emit(down, (point, screenPoint) {
      final event = MapEventDragStart(point: point, screenPoint: screenPoint);
      _drag = event;
      final pending = _dragPending = _pendingOf(
        _handlers.onDragStart?.call(event),
      );
      unawaited(
        pending?.then((_) {
          if (!identical(_dragPending, pending)) return;
          _dragPending = null;
          // The pan that wasn't prevented catches up.
          if (!event.defaultPrevented && _pans) {
            widget.camera.panned += _held;
          }
          _held = Offset.zero;
        }),
      );
    });
  }

  void _onPanUpdate(DragUpdateDetails details) {
    _position = details.localPosition;
    if (_drag case final drag?) {
      final onDrag = _handlers.onDrag;
      if (onDrag != null) {
        _handlers.emit(
          details.localPosition,
          (point, screenPoint) =>
              onDrag(MapEventDrag(point: point, screenPoint: screenPoint)),
        );
      }
      if (drag.defaultPrevented || !_pans) return;
      if (_dragPending != null) {
        _held += details.delta;
        return;
      }
    }
    if (_pans) widget.camera.panned += details.delta;
  }

  void _onPanEnd(DragEndDetails details) {
    final drag = _drag;
    final position = _position;
    _drag = null;
    _dragPending = null;
    _down = null;
    if (drag == null || position == null) return;
    final onDragEnd = _handlers.onDragEnd;
    if (onDragEnd == null) return;
    _handlers.emit(
      position,
      (point, screenPoint) =>
          onDragEnd(MapEventDragEnd(point: point, screenPoint: screenPoint)),
    );
  }

  void _onDoubleTapDown(TapDownDetails details) {
    _doubleTap = details.localPosition;
    _doubleClick = null;
    _doubleClickPending = null;
    final onDoubleClick = _handlers.onDoubleClick;
    if (onDoubleClick == null) return;
    _handlers.emit(details.localPosition, (point, screenPoint) {
      final event = MapEventDoubleClick(point: point, screenPoint: screenPoint);
      _doubleClick = event;
      _doubleClickPending = _pendingOf(onDoubleClick(event));
    });
  }

  void _onDoubleTap() {
    final event = _doubleClick;
    final pending = _doubleClickPending;
    if (_doubleTap == null) return;
    _doubleTap = null;
    void zoomIn() {
      if (_zoomsOnDoubleTap && !(event?.defaultPrevented ?? false)) {
        widget.camera.zoomed += 1;
      }
    }

    if (pending == null) {
      zoomIn();
    } else {
      unawaited(pending.then((_) => zoomIn()));
    }
  }

  @override
  Widget build(BuildContext context) {
    final handlers = _handlers;
    final doubleTaps = _zoomsOnDoubleTap || handlers.onDoubleClick != null;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) => _down = event.localPosition,
      onPointerHover: switch (handlers.onPointerMove) {
        final onPointerMove? => (event) => handlers.emit(
          event.localPosition,
          (point, screenPoint) => onPointerMove(
            MapEventPointerMove(point: point, screenPoint: screenPoint),
          ),
        ),
        null => null,
      },
      child: MouseRegion(
        opaque: false,
        onExit: switch (handlers.onPointerLeave) {
          final onPointerLeave? => (_) => onPointerLeave(
            const MapEventPointerLeave(),
          ),
          null => null,
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: switch (handlers.onClick) {
            final onClick? => (details) => handlers.emit(
              details.localPosition,
              (point, screenPoint) => onClick(
                MapEventClick(point: point, screenPoint: screenPoint),
              ),
            ),
            null => null,
          },
          onSecondaryTapUp: switch (handlers.onSecondaryClick) {
            final onSecondaryClick? => (details) => handlers.emit(
              details.localPosition,
              (point, screenPoint) => onSecondaryClick(
                MapEventSecondaryClick(point: point, screenPoint: screenPoint),
              ),
            ),
            null => null,
          },
          onLongPressStart: switch (handlers.onLongClick) {
            final onLongClick? => (details) => handlers.emit(
              details.localPosition,
              (point, screenPoint) => onLongClick(
                MapEventLongClick(point: point, screenPoint: screenPoint),
              ),
            ),
            null => null,
          },
          onDoubleTapDown: doubleTaps ? _onDoubleTapDown : null,
          onDoubleTap: doubleTaps ? _onDoubleTap : null,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          dragStartBehavior: DragStartBehavior.down,
          child: widget.child,
        ),
      ),
    );
  }
}
