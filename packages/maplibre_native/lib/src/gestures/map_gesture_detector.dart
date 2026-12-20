import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// The map's gesture recognizer, as [MapGestureDetector] sees it.
abstract interface class MapGestureTarget {
  /// Whether the recognizer takes inputs: the map exists.
  bool get ready;

  /// Hands [input] to the recognizer. Its result, and those of the ticks
  /// that follow it, go to [onResult].
  void handle(mln.GestureInput input);

  /// Sets the recognizer's options, from the next input on.
  void setOptions(mln.GestureOptions options);

  /// Receives every result of the recognizer.
  abstract ValueSetter<mln.GestureResult>? onResult;
}

/// Hands the raw pointers on the map to the map's gesture recognizer, which
/// recognizes the gestures and moves the camera, and reports the map events
/// of [handlers].
///
/// The recognizer takes part in Flutter's gesture arena: it claims the
/// pointers once a gesture crosses its thresholds, a long press or a drag
/// that reports its events starts, so that a scroll view around the map
/// can still take the pointers of a gesture that the map didn't claim. A
/// one-finger drag that reports its events goes down deferred: the
/// recognizer holds it once it crosses its slop until
/// [MapGestureHandlers.onDragStart] decides whether it pans (see
/// `gestures.md`). Scroll wheels, trackpad pinches and keys reach the
/// recognizer as camera deltas.
///
/// With [MapGestures.cooperative], a one-finger touch drag doesn't pan, so
/// it never claims the pointer and a scroll view around the map wins it,
/// and a scroll wheel without Ctrl or Cmd leaves the signal to the scroll
/// view. The detector shows a hint over the map while it lets one pass.
///
/// A mouse over a map that a drag pans shows the grab cursor, and the
/// grabbing cursor while its primary button is down or it drags a feature.
class MapGestureDetector extends StatefulWidget {
  /// Creates a map gesture detector.
  const MapGestureDetector({
    required this.handlers,
    required this.target,
    required this.child,
    super.key,
  });

  /// What the gestures may do, and the events they report.
  final MapGestureHandlers handlers;

  /// The map's gesture recognizer.
  final MapGestureTarget target;

  /// The platform widget.
  final Widget child;

  /// Logical pixels per pixel of a wheel event's scroll delta, so that a
  /// wheel notch zooms as far as in MapLibre GL JS.
  ///
  /// Flutter web takes the CSS pixels of a browser wheel event as physical
  /// pixels and divides them by the device pixel ratio, except on macOS,
  /// where it multiplies them first. So on a 2x screen a wheel notch would
  /// zoom half as far.
  @visibleForTesting
  static double wheelPixelScale({
    required bool isWeb,
    required TargetPlatform platform,
    required double devicePixelRatio,
  }) => isWeb && platform != TargetPlatform.macOS ? devicePixelRatio : 1;

  @override
  State<MapGestureDetector> createState() => _MapGestureDetectorState();
}

/// A pointer that went down on the map.
class _Pointer {
  _Pointer({
    required this.mouse,
    required this.secondary,
    required this.position,
    this.cooperative = false,
    this.defers = false,
  }) : origin = position;

  /// Whether it is a mouse.
  final bool mouse;

  /// Whether it is the secondary mouse button, whose tap is a secondary
  /// click.
  final bool secondary;

  /// Whether it is a lone touch that [MapGestures.cooperative] leaves to
  /// the page.
  final bool cooperative;

  /// Whether its drag waits for `onDragStart`.
  final bool defers;

  /// Where it went down.
  final Offset origin;

  /// Where it is.
  Offset position;

  /// Whether its drag showed the cooperative hint.
  bool hinted = false;
}

/// A tap that the recognizer reported.
class _Tap {
  const _Tap(this.position, {required this.secondary, required this.waits});

  final Offset position;

  /// Whether it is a tap of the secondary mouse button.
  final bool secondary;

  /// Whether its click waits for the single tap.
  final bool waits;
}

/// How many released pointers the detector remembers. The recognizer
/// reports a pointer's tap with its release, so only the pointers released
/// together with it matter; drags leave theirs until they are pushed out.
const _maxReleased = 16;

class _MapGestureDetectorState extends State<MapGestureDetector> {
  /// The pointers that the recognizer tracks.
  final _pointers = <int, _Pointer>{};

  /// Whether the pointers that went up were secondary, for the taps that the
  /// recognizer reports after they lifted.
  final _released = <int, bool>{};

  /// The recognizer's member of the gesture arena.
  _MapPointerRecognizer? _arena;

  /// The held modifier keys that the recognizer knows of.
  mln.GestureMode _modes = mln.GestureMode.none;

  /// The drag that reports its events: its pointer, its start event, and
  /// whether its start callback still runs.
  int? _dragPointer;
  MapEventDragStart? _drag;
  var _dragDeciding = false;

  /// Whether a drag that doesn't pan keeps the pointers that follow it from
  /// moving the map, until every pointer is up.
  var _held = false;

  /// The box that a box-zoom drag draws.
  Rect? _box;

  /// Whether the recognizer's latest result reported a pointer gesture that
  /// drives the camera.
  var _gestureActive = false;

  /// The mouse pointer that shows the grabbing cursor.
  int? _grabPointer;

  /// The cooperative hint that shows or fades out, whether it shows, and
  /// the timer that fades it out.
  CooperativeHint? _hint;
  var _hintVisible = false;
  Timer? _hintTimer;

  /// The scale and rotation of the running trackpad pinch so far.
  var _panZoomScale = 1.0;
  var _panZoomRotation = 0.0;

  /// Takes the keys while the map has the focus.
  final _focusNode = FocusNode(debugLabel: 'MapGestureDetector');

  MapGestureHandlers get _handlers => widget.handlers;

  MapGestures get _gestures => _handlers.gestures;

  /// The cooperative gestures, null while the map takes every pointer.
  CooperativeGestures? get _cooperative => switch (_gestures) {
    final CooperativeGestures gestures => gestures,
    DirectGestures() => null,
  };

  MapMovements get _movements => _handlers.movements;

  /// Whether a click waits until it can't be a double tap.
  bool get _clickWaitsForDoubleTap =>
      _handlers.onDoubleClick != null ||
      (_gestures.doubleTap != null && _movements.zoom);

  /// Whether a drag with the mouse pans the map.
  bool get _canPan => _gestures.mouseDrag != null && _movements.pan;

  @override
  void initState() {
    super.initState();
    widget.target.onResult = _onResult;
    _applyOptions();
  }

  @override
  void didUpdateWidget(MapGestureDetector oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.target, widget.target)) {
      oldWidget.target.onResult = null;
      widget.target.onResult = _onResult;
    }
    _applyOptions();
  }

  @override
  void dispose() {
    widget.target.onResult = null;
    _hintTimer?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  /// Whether the map left the tree, where the recognizer's disposal cancels
  /// its pointers and nothing may rebuild.
  var _deactivated = false;

  @override
  void deactivate() {
    _deactivated = true;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _deactivated = false;
  }

  /// Runs [change], and rebuilds unless the map left the tree.
  void _update(VoidCallback change) {
    if (_deactivated || !mounted) {
      change();
    } else {
      setState(change);
    }
  }

  void _applyOptions() {
    widget.target.setOptions(_gestures.toMln(_movements));
  }

  @override
  Widget build(BuildContext context) {
    final onPointerMove = _handlers.onPointerMove;
    final onPointerLeave = _handlers.onPointerLeave;
    final box = _box;
    final cooperative = _cooperative;
    final hint = _hint;
    // The whole map takes part in gestures, whatever its child hit-tests. The
    // opaque listener is the outermost widget, so that the map reports the
    // hit to its ancestors: a MouseRegion that isn't opaque reports a miss,
    // which would hide the pointer from the app's widgets around the map and
    // pass it on to the widgets behind it.
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerHover: switch (onPointerMove) {
        final onPointerMove? => (event) => _handlers.emit(
          event.localPosition,
          (point, screenPoint) => onPointerMove(
            MapEventPointerMove(point: point, screenPoint: screenPoint),
          ),
        ),
        null => null,
      },
      onPointerSignal: _onPointerSignal,
      onPointerPanZoomStart: _onPanZoomStart,
      onPointerPanZoomUpdate: _onPanZoomUpdate,
      onPointerPanZoomEnd: _onPanZoomEnd,
      // Always there, so that the child keeps its state when the callback
      // comes or goes.
      child: MouseRegion(
        opaque: false,
        // The cursors of the app's widgets on the map come first.
        cursor: _grabPointer != null
            ? SystemMouseCursors.grabbing
            : _canPan
            ? SystemMouseCursors.grab
            : MouseCursor.defer,
        onExit: switch (onPointerLeave) {
          final onPointerLeave? => (_) => onPointerLeave(
            const MapEventPointerLeave(),
          ),
          null => null,
        },
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _MapPointerRecognizer:
                GestureRecognizerFactoryWithHandlers<_MapPointerRecognizer>(
                  () => _MapPointerRecognizer(debugOwner: this),
                  (recognizer) => _arena = recognizer..detector = this,
                ),
          },
          // The default semantics only find Flutter's own recognizers, so
          // the long press action is given here.
          semantics: _LongClickSemantics(switch (_handlers.onLongClick) {
            final onLongClick? => (position) => _handlers.emit(
              position,
              (point, screenPoint) => onLongClick(
                MapEventLongClick(point: point, screenPoint: screenPoint),
              ),
            ),
            null => null,
          }),
          child: Focus(
            focusNode: _focusNode,
            canRequestFocus: _gestures.keyboard != null || _box != null,
            onKeyEvent: _onKeyEvent,
            child: Stack(
              alignment: Alignment.topLeft,
              fit: StackFit.passthrough,
              children: [
                widget.child,
                if (box != null)
                  Positioned.fromRect(
                    rect: box,
                    child: const IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Color(0x80FFFFFF),
                          border: Border.fromBorderSide(
                            BorderSide(color: Color(0xFF202020), width: 2),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (cooperative != null && hint != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _hintVisible ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        onEnd: () {
                          if (!_hintVisible) setState(() => _hint = null);
                        },
                        child: Builder(
                          builder: (context) {
                            final text = cooperative.textOf(hint);
                            return cooperative.hintBuilder?.call(
                                  context,
                                  hint,
                                  text,
                                ) ??
                                _CooperativeHintOverlay(text);
                          },
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Pointers

  /// Whether the recognizer takes [event]: no mouse button but the primary
  /// and the secondary one means anything to it.
  bool _allows(PointerDownEvent event) {
    if (!widget.target.ready) return false;
    if (event.kind != PointerDeviceKind.mouse) return true;
    return event.buttons == kPrimaryMouseButton ||
        event.buttons == kSecondaryMouseButton;
  }

  void _onPointerDown(PointerDownEvent event) {
    final mouse = event.kind == PointerDeviceKind.mouse;
    // A click focuses the map for the keyboard, as in a browser. A touch
    // doesn't, so that it doesn't close the on-screen keyboard.
    if (mouse && _gestures.keyboard != null) _focusNode.requestFocus();
    // A second pointer ends the drag, and the pinch that it starts.
    _endDrag();
    _syncModes();
    final secondary = mouse && event.buttons == kSecondaryMouseButton;
    final gestures = _gestures;
    final movements = _movements;
    // A lone touch drag scrolls the page instead; a second finger moves the
    // map.
    final cooperative =
        gestures is CooperativeGestures && !mouse && _pointers.isEmpty;
    if (!mouse && _pointers.isNotEmpty) _hideHint();
    final mln.GestureDragAction dragAction;
    var flags = mln.GesturePointerFlag.none;
    if (_held) {
      dragAction = mln.GestureDragAction.none;
    } else if (secondary) {
      // Rotates and tilts as in MapLibre GL JS.
      dragAction =
          gestures.secondaryDrag != null &&
              (movements.rotate || movements.pitch)
          ? mln.GestureDragAction.rotate
          : mln.GestureDragAction.none;
    } else {
      // A drag that reports its events waits for onDragStart, unless held
      // keys make it rotate or draw a box.
      dragAction = _handlers.reportsDrags && _modes == mln.GestureMode.none
          ? mln.GestureDragAction.defer
          : cooperative
          ? mln.GestureDragAction.none
          : mln.GestureDragAction.pan;
      if (!mouse &&
          (gestures.pinch != null || gestures.twoFingerDrag != null)) {
        flags = flags | mln.GesturePointerFlag.allowPinch;
      }
      if (gestures.doubleTapDrag != null && movements.zoom) {
        flags = flags | mln.GesturePointerFlag.allowTapDrag;
      }
    }
    _pointers[event.pointer] = _Pointer(
      mouse: mouse,
      secondary: secondary,
      position: event.localPosition,
      cooperative: cooperative && !_held,
      defers: dragAction == mln.GestureDragAction.defer,
    );
    if (mouse && !secondary && _modes == mln.GestureMode.none && _canPan) {
      setState(() => _grabPointer = event.pointer);
    }
    widget.target.handle(
      mln.GestureInput.pointerDown(
        mln.GesturePointerDown(
          id: event.pointer,
          kind: event.kind.toMln(),
          position: event.localPosition.toMln(),
          dragAction: dragAction,
          flags: flags,
        ),
      ),
    );
  }

  void _onPointerMove(PointerMoveEvent event) {
    final pointer = _pointers[event.pointer];
    if (pointer == null) return;
    pointer.position = event.localPosition;
    _syncModes();
    widget.target.handle(
      mln.GestureInput.pointerMove(
        mln.GesturePointer(
          id: event.pointer,
          position: event.localPosition.toMln(),
        ),
      ),
    );
    _hintBlocked(pointer);
    if (event.pointer != _dragPointer) return;
    final onDrag = _handlers.onDrag;
    if (onDrag == null) return;
    _handlers.emit(
      event.localPosition,
      (point, screenPoint) =>
          onDrag(MapEventDrag(point: point, screenPoint: screenPoint)),
    );
  }

  void _onPointerUp(PointerUpEvent event) {
    final pointer = _pointers.remove(event.pointer);
    if (pointer == null) return;
    pointer.position = event.localPosition;
    _release(event.pointer, pointer);
    widget.target.handle(
      mln.GestureInput.pointerUp(
        mln.GesturePointer(
          id: event.pointer,
          position: event.localPosition.toMln(),
        ),
      ),
    );
  }

  /// Takes [pointer] away from the recognizer: it was cancelled, the arena
  /// gave it to another recognizer, or Escape stopped its box zoom.
  void _cancelPointer(int pointer) {
    final state = _pointers.remove(pointer);
    if (state == null) return;
    _release(pointer, state);
    widget.target.handle(
      mln.GestureInput.pointerCancel(mln.GesturePointer(id: pointer)),
    );
  }

  void _release(int id, _Pointer pointer) {
    if (id == _dragPointer) _endDrag(position: pointer.position);
    if (id == _grabPointer) _update(() => _grabPointer = null);
    _released[id] = pointer.secondary;
    while (_released.length > _maxReleased) {
      _released.remove(_released.keys.first);
    }
    if (_pointers.isEmpty) _held = false;
  }

  /// Tells the recognizer of the held Shift and Ctrl keys, which make a
  /// primary drag draw a box or rotate.
  void _syncModes() {
    final keyboard = HardwareKeyboard.instance;
    var modes = mln.GestureMode.none;
    if (_gestures.secondaryDrag != null && keyboard.isControlPressed) {
      modes = modes | mln.GestureMode.rotate;
    }
    if (_gestures.boxZoom != null &&
        _movements.zoom &&
        keyboard.isShiftPressed) {
      modes = modes | mln.GestureMode.boxZoom;
    }
    if (modes == _modes) return;
    _modes = modes;
    widget.target.handle(mln.GestureInput.modes(modes));
  }

  // Results

  void _onResult(mln.GestureResult result) {
    if (!mounted) return;
    _gestureActive = result.pointerGestureActive;
    if (result.pointerGestureActive) _arena?.claim();
    for (final event in result.events) {
      switch (event) {
        case mln.GestureEventTap(:final value):
          final tap = _Tap(
            value.position.toOffset(),
            secondary: _isSecondary(value.id),
            waits: _clickWaitsForDoubleTap,
          );
          _released.remove(value.id);
          _previousTap = _lastTap;
          _lastTap = tap;
          if (tap.secondary) {
            // Browsers know double clicks only of the primary button, so a
            // secondary tap ends the wait of the click before it.
            _emitWaitingClick();
            _emitSecondaryClick(tap.position);
          } else if (tap.waits) {
            _waitingClick ??= tap;
          } else {
            _emitClick(tap.position);
          }
        case mln.GestureEventSingleTap():
          _emitWaitingClick();
        case mln.GestureEventDoubleTap(:final value):
          if (_previousTap?.secondary ?? false) {
            // Not a double click either: the primary tap gets its click.
            _emitWaitingClick();
          } else if (!(_lastTap?.secondary ?? false)) {
            _waitingClick = null;
            _onDoubleTap(value.position.toOffset());
          }
        case mln.GestureEventLongPress(:final value):
          _arena?.claim();
          _emitLongClick(value.position.toOffset());
        case mln.GestureEventDragPending(:final value):
          _onDragPending(value);
        default:
      }
    }
    final box = result.boxZoomActive
        ? Rect.fromPoints(
            result.boxZoom.min.toOffset(),
            result.boxZoom.max.toOffset(),
          )
        : null;
    if (box == _box) return;
    // A box takes the focus for Escape, even without the keyboard gestures,
    // and gives it back when it ends.
    if (_box == null && box != null) {
      _focusNode
        ..canRequestFocus = true
        ..requestFocus();
    }
    setState(() => _box = box);
  }

  /// The latest tap, and the one before, which a double tap pairs.
  _Tap? _lastTap;
  _Tap? _previousTap;

  /// The primary tap whose click waits until it can't be a double tap.
  _Tap? _waitingClick;

  void _emitWaitingClick() {
    final tap = _waitingClick;
    if (tap == null) return;
    _waitingClick = null;
    _emitClick(tap.position);
  }

  bool _isSecondary(int id) =>
      _pointers[id]?.secondary ?? _released[id] ?? false;

  void _emitClick(Offset position) {
    final onClick = _handlers.onClick;
    if (onClick == null) return;
    _handlers.emit(
      position,
      (point, screenPoint) =>
          onClick(MapEventClick(point: point, screenPoint: screenPoint)),
    );
  }

  void _emitSecondaryClick(Offset position) {
    final onSecondaryClick = _handlers.onSecondaryClick;
    if (onSecondaryClick == null) return;
    _handlers.emit(
      position,
      (point, screenPoint) => onSecondaryClick(
        MapEventSecondaryClick(point: point, screenPoint: screenPoint),
      ),
    );
  }

  void _emitLongClick(Offset position) {
    final onLongClick = _handlers.onLongClick;
    if (onLongClick == null) return;
    _handlers.emit(
      position,
      (point, screenPoint) => onLongClick(
        MapEventLongClick(point: point, screenPoint: screenPoint),
      ),
    );
  }

  /// Asks `onDoubleClick`, then zooms in unless it prevented the zoom.
  void _onDoubleTap(Offset position) {
    final onDoubleClick = _handlers.onDoubleClick;
    MapEventDoubleClick? doubleClick;
    if (onDoubleClick != null) {
      _handlers.emit(position, (point, screenPoint) {
        doubleClick = MapEventDoubleClick(
          point: point,
          screenPoint: screenPoint,
        );
      });
    }
    final event = doubleClick;
    final result = onDoubleClick == null || event == null
        ? null
        : _guard(() => onDoubleClick(event), 'a double click');
    void zoomIn() {
      final doubleTap = _gestures.doubleTap;
      if (!mounted ||
          (event?.defaultPrevented ?? false) ||
          doubleTap == null ||
          !_movements.zoom) {
        return;
      }
      final atTap = doubleTap.anchor == GestureAnchor.focalPoint;
      widget.target.handle(
        mln.GestureInput.delta(
          mln.GestureDelta(
            hasAnchor: atTap,
            anchor: atTap ? position.toMln() : const mln.ScreenPoint(),
            discrete: true,
            zoom: doubleTap.zoomLevels,
          ),
        ),
      );
    }

    if (result is Future<void>) {
      unawaited(result.then((_) => zoomIn()));
    } else {
      zoomIn();
    }
  }

  // Drags

  /// A deferred drag crossed its slop: reports its start, and tells the
  /// recognizer once `onDragStart` is done whether it pans.
  void _onDragPending(mln.GestureDragPending pending) {
    final id = pending.id;
    final pointer = _pointers[id];
    if (pointer == null) return;
    MapEventDragStart? event;
    _handlers.emit(pending.origin.toOffset(), (point, screenPoint) {
      event = MapEventDragStart(point: point, screenPoint: screenPoint);
    });
    final drag = event;
    if (drag == null) {
      _settle(id, pan: true);
      return;
    }
    // The drag is the map's now, also when it holds the camera, so that a
    // scroll view around the map doesn't take it. A cooperative touch waits
    // for onDragStart: only a drag that it prevented, such as a feature
    // drag, is the map's.
    if (!pointer.cooperative) _arena?.claim();
    if (pointer.mouse) setState(() => _grabPointer = id);
    _dragPointer = id;
    _drag = drag;
    final onDragStart = _handlers.onDragStart;
    final result = onDragStart == null
        ? null
        : _guard(() => onDragStart(drag), 'a drag start');
    if (result is Future<void>) {
      _dragDeciding = true;
      unawaited(
        result.then((_) {
          if (!identical(_drag, drag) && _pointers.containsKey(id)) {
            // The drag ended while its start ran, and its pointer pinches.
            _decide(id, pan: false);
            return;
          }
          _dragDeciding = false;
          _settle(id, pan: !drag.defaultPrevented);
        }),
      );
    } else {
      _settle(id, pan: !drag.defaultPrevented);
    }
  }

  /// Decides the deferred drag of [id]. A cooperative touch claims a drag
  /// that doesn't pan, and leaves one that would pan to the page.
  void _settle(int id, {required bool pan}) {
    final pointer = _pointers[id];
    if (pointer == null || !pointer.cooperative) {
      _decide(id, pan: pan);
    } else if (pan) {
      _decide(id, pan: false, hold: false);
      _hintBlocked(pointer, force: true);
    } else {
      _arena?.claim();
      _decide(id, pan: false);
    }
  }

  /// Tells the recognizer whether the deferred drag of [id] pans, from where
  /// it went down, or leaves the map where it is.
  void _decide(int id, {required bool pan, bool hold = true}) {
    if (!mounted || !_pointers.containsKey(id)) return;
    if (!pan && hold) _held = true;
    widget.target.handle(
      mln.GestureInput.dragDecision(
        mln.GestureDragDecision(
          id: id,
          dragAction: pan
              ? mln.GestureDragAction.pan
              : mln.GestureDragAction.none,
        ),
      ),
    );
  }

  /// Reports the end of the drag that reports its events, if one runs, at
  /// [position] or where its pointer is.
  void _endDrag({Offset? position}) {
    final id = _dragPointer;
    final drag = _drag;
    _dragPointer = null;
    _drag = null;
    if (id == null || drag == null) return;
    // A drag that didn't pan keeps the pointers that stay down from moving
    // the map.
    if (drag.defaultPrevented || _dragDeciding) _held = true;
    _dragDeciding = false;
    final end = position ?? _pointers[id]?.position;
    final onDragEnd = _handlers.onDragEnd;
    if (onDragEnd == null || end == null) return;
    _handlers.emit(
      end,
      (point, screenPoint) =>
          onDragEnd(MapEventDragEnd(point: point, screenPoint: screenPoint)),
    );
  }

  // Deltas

  void _delta({
    Offset pan = Offset.zero,
    double zoom = 0,
    double bearing = 0,
    double pitch = 0,
    Offset? anchor,
    bool discrete = true,
  }) => widget.target.handle(
    mln.GestureInput.delta(
      mln.GestureDelta(
        hasAnchor: anchor != null,
        anchor: anchor?.toMln() ?? const mln.ScreenPoint(),
        discrete: discrete,
        pan: pan.toMln(),
        zoom: zoom,
        bearing: bearing,
        pitch: pitch,
      ),
    ),
  );

  void _onPointerSignal(PointerSignalEvent event) {
    if (!widget.target.ready || !_movements.zoom) return;
    final double levels;
    switch (event) {
      case PointerScrollEvent(:final scrollDelta)
          when _gestures.scrollWheel != null:
        if (_cooperative != null && !_zoomKeyPressed) {
          // Leaves the signal to a scroll view around the map.
          if (scrollDelta.dy != 0) _showHint(CooperativeHint.scrollWheel);
          return;
        }
        final scale = MapGestureDetector.wheelPixelScale(
          isWeb: kIsWeb,
          platform: defaultTargetPlatform,
          devicePixelRatio: View.of(context).devicePixelRatio,
        );
        levels = -scrollDelta.dy * scale * _gestures.scrollWheel!.zoomPerPixel;
      // A trackpad pinch where the platform reports it as a signal, as on
      // the web.
      case PointerScaleEvent(:final scale)
          when _gestures.pinch != null && scale > 0:
        levels = log(scale) / ln2;
      default:
        return;
    }
    if (levels == 0 || !levels.isFinite) return;
    // The resolver gives the signal to the innermost widget that asks, so
    // that a scroll view around the map doesn't scroll as well.
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (event) => _delta(zoom: levels, anchor: event.localPosition),
    );
  }

  void _onPanZoomStart(PointerPanZoomStartEvent event) {
    _panZoomScale = 1;
    _panZoomRotation = 0;
  }

  /// A trackpad's two-finger pan, pinch and twist, as continuous deltas.
  void _onPanZoomUpdate(PointerPanZoomUpdateEvent event) {
    if (!widget.target.ready || _gestures.pinch == null) return;
    final movements = _movements;
    final scale = event.scale / _panZoomScale;
    final rotation = event.rotation - _panZoomRotation;
    _panZoomScale = event.scale;
    _panZoomRotation = event.rotation;
    var zoom = movements.zoom && scale > 0 && scale.isFinite
        ? log(scale) / ln2
        : 0.0;
    // A cooperative map only zooms by a pinch. Its two-finger scroll zooms
    // by the vertical pan while Ctrl or Cmd is held, as a wheel does and as
    // a trackpad scroll does in MapLibre GL JS, whose trackpad scrolls are
    // wheel events.
    final cooperative = _cooperative != null;
    final keyPressed = cooperative && _zoomKeyPressed;
    final blocked = cooperative && !keyPressed;
    // A clockwise twist is a positive rotation in Flutter and turns the
    // map's content with the fingers.
    final bearing = movements.rotate && !blocked ? -rotation * 180 / pi : 0.0;
    final pan = movements.pan && !cooperative
        ? event.localPanDelta
        : Offset.zero;
    final scrollWheel = _gestures.scrollWheel;
    if (keyPressed && scrollWheel != null && movements.zoom) {
      // Fingers that move up scroll the page down, which zooms out.
      zoom += event.localPanDelta.dy * scrollWheel.zoomPerPixel;
    }
    if (blocked && zoom == 0 && event.localPanDelta != Offset.zero) {
      _showHint(CooperativeHint.scrollWheel);
    }
    if (zoom == 0 && bearing == 0 && pan == Offset.zero) return;
    _delta(
      pan: pan,
      zoom: zoom,
      bearing: bearing,
      anchor: event.localPosition,
      discrete: false,
    );
  }

  void _onPanZoomEnd(PointerPanZoomEndEvent event) {
    if (!widget.target.ready) return;
    widget.target.handle(
      const mln.GestureInput.deltaEnd(mln.GestureDeltaEnd()),
    );
  }

  /// Whether Ctrl or Cmd is held, which lets a cooperative map zoom with
  /// the wheel.
  bool get _zoomKeyPressed {
    final keyboard = HardwareKeyboard.instance;
    return keyboard.isControlPressed || keyboard.isMetaPressed;
  }

  // Cooperative hints

  /// Shows the touch hint once the lone touch [pointer] that the map leaves
  /// to the page drags past its slop, and keeps it while the drag goes on.
  /// A drag that waits for `onDragStart` shows it only once that decided
  /// ([force]).
  void _hintBlocked(_Pointer pointer, {bool force = false}) {
    if (!pointer.cooperative || _pointers.length != 1) return;
    if (!force && !pointer.hinted) {
      if (pointer.defers || _gestureActive) return;
      final slop = _gestures.metrics.touchSlop;
      if ((pointer.position - pointer.origin).distance <= slop) return;
    }
    pointer.hinted = true;
    _showHint(CooperativeHint.touch);
  }

  /// Shows [hint] until [CooperativeGestures.hintDuration] passed without
  /// another call.
  void _showHint(CooperativeHint hint) {
    final cooperative = _cooperative;
    if (cooperative == null) return;
    _hintTimer?.cancel();
    _hintTimer = Timer(cooperative.hintDuration, _hideHint);
    if (_hint == hint && _hintVisible) return;
    setState(() {
      _hint = hint;
      _hintVisible = true;
    });
  }

  /// Fades the hint out.
  void _hideHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    if (!mounted || !_hintVisible) return;
    setState(() => _hintVisible = false);
  }

  /// Moves the camera by the arrow, `+` and `-` keys, as in MapLibre GL JS.
  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !widget.target.ready) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (event.logicalKey == LogicalKeyboardKey.escape && _box != null) {
      // Stops the box zoom of the mouse.
      _pointers.keys.toList().forEach(_cancelPointer);
      return KeyEventResult.handled;
    }
    final steps = _gestures.keyboard;
    if (steps == null ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final shift = keyboard.isShiftPressed;
    final movements = _movements;
    final key = event.logicalKey;
    switch (key) {
      case LogicalKeyboardKey.equal ||
              LogicalKeyboardKey.add ||
              LogicalKeyboardKey.numpadAdd
          when movements.zoom:
        _delta(zoom: steps.zoomLevels * (shift ? 2 : 1));
      case LogicalKeyboardKey.minus || LogicalKeyboardKey.numpadSubtract
          when movements.zoom:
        _delta(zoom: -steps.zoomLevels * (shift ? 2 : 1));
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight
          when shift && movements.rotate:
        _delta(
          bearing: key == LogicalKeyboardKey.arrowLeft
              ? -steps.bearingDegrees
              : steps.bearingDegrees,
        );
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown
          when shift && movements.pitch:
        _delta(
          pitch: key == LogicalKeyboardKey.arrowUp
              ? steps.pitchDegrees
              : -steps.pitchDegrees,
        );
      // The arrow shows more of the map in its direction, so the content
      // moves the other way.
      case LogicalKeyboardKey.arrowLeft ||
              LogicalKeyboardKey.arrowRight ||
              LogicalKeyboardKey.arrowUp ||
              LogicalKeyboardKey.arrowDown
          when !shift && movements.pan:
        _delta(
          pan: switch (key) {
            LogicalKeyboardKey.arrowLeft => Offset(steps.panPixels, 0),
            LogicalKeyboardKey.arrowRight => Offset(-steps.panPixels, 0),
            LogicalKeyboardKey.arrowUp => Offset(0, steps.panPixels),
            _ => Offset(0, -steps.panPixels),
          },
        );
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// Runs [callback] and reports its errors, also those of the [Future] it
  /// returns, which then completes normally.
  FutureOr<void> _guard(FutureOr<void> Function() callback, String what) {
    void report(Object error, StackTrace stack) => FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'maplibre',
        context: ErrorDescription('while handling $what'),
      ),
    );
    try {
      final result = callback();
      if (result is Future<void>) return result.catchError(report);
      return null;
    } on Object catch (error, stack) {
      report(error, stack);
      return null;
    }
  }
}

/// The map's member of the gesture arena: hands the pointers that go down on
/// the map to the recognizer, claims them once the map's gesture starts,
/// and takes them back from the recognizer when another member wins.
///
/// The release of a pointer whose arena is still open waits until the
/// arena decides: the recognizer gets it if the map wins, and a cancel if
/// another member does. So a tap on a widget over the map that shares the
/// pointers with it, such as a cluster of a widget layer, is no tap of the
/// map, while a drag that starts on the widget still pans the map.
class _MapPointerRecognizer extends OneSequenceGestureRecognizer {
  _MapPointerRecognizer({super.debugOwner});

  _MapGestureDetectorState? detector;

  /// The pointers whose arena the map won while they are down.
  final _accepted = <int>{};

  /// The releases that wait for the arena of their pointer.
  final _releases = <int, PointerUpEvent>{};

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      (detector?._allows(event) ?? false) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    detector?._onPointerDown(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    final detector = this.detector;
    switch (event) {
      case PointerMoveEvent():
        detector?._onPointerMove(event);
      case PointerUpEvent():
        stopTrackingPointer(event.pointer);
        if (_accepted.remove(event.pointer)) {
          detector?._onPointerUp(event);
        } else {
          _releases[event.pointer] = event;
        }
      case PointerCancelEvent():
        _accepted.remove(event.pointer);
        detector?._cancelPointer(event.pointer);
        stopTrackingPointer(event.pointer);
    }
  }

  /// Wins the arenas of the pointers that are down.
  void claim() => resolve(GestureDisposition.accepted);

  @override
  void acceptGesture(int pointer) {
    final release = _releases.remove(pointer);
    if (release != null) {
      detector?._onPointerUp(release);
    } else if (detector?._pointers.containsKey(pointer) ?? false) {
      _accepted.add(pointer);
    }
  }

  @override
  void rejectGesture(int pointer) {
    _accepted.remove(pointer);
    _releases.remove(pointer);
    detector?._cancelPointer(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {}

  @override
  String get debugDescription => 'map gestures';
}

/// The long press action of the map's semantics, a long click at the center
/// of the map.
class _LongClickSemantics extends SemanticsGestureDelegate {
  const _LongClickSemantics(this.onLongClick);

  /// Reports a long click at a position in the map, or null without one.
  final void Function(Offset localPosition)? onLongClick;

  @override
  void assignSemantics(RenderSemanticsGestureHandler renderObject) {
    renderObject.onLongPress = switch (onLongClick) {
      final onLongClick? => () => onLongClick(renderObject.paintBounds.center),
      null => null,
    };
  }
}

/// The default hint of [CooperativeGestures]: its text in white on a dark
/// veil over the map.
class _CooperativeHintOverlay extends StatelessWidget {
  const _CooperativeHintOverlay(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: const Color(0x99000000),
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 20),
        ),
      ),
    ),
  );
}
