import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/gestures/map_gesture_detector.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Records the inputs of the detector and answers with the results of
/// [respond], like the map's recognizer.
class _Target implements MapGestureTarget {
  final inputs = <mln.GestureInput>[];
  mln.GestureOptions? options;
  mln.GestureResult Function(mln.GestureInput input)? respond;

  @override
  bool ready = true;

  @override
  ValueSetter<mln.GestureResult>? onResult;

  @override
  void handle(mln.GestureInput input) {
    inputs.add(input);
    onResult?.call(respond?.call(input) ?? mln.GestureResult());
  }

  @override
  void setOptions(mln.GestureOptions options) => this.options = options;

  /// Reports [events] as the result of a tick.
  void tick(List<mln.GestureEvent> events, {bool active = false}) => onResult
      ?.call(mln.GestureResult(events: events, pointerGestureActive: active));

  Iterable<T> of<T extends mln.GestureInput>() => inputs.whereType<T>();
}

mln.GestureTap _tap(Offset position, {int id = 0}) =>
    mln.GestureTap(id: id, position: position.toMln());

const _center = Offset(400, 300);

void main() {
  late _Target target;
  late List<Object> events;

  setUp(() {
    target = _Target();
    events = [];
  });

  Future<void> pumpMap(
    WidgetTester tester, {
    MapGestures gestures = const MapGestures(),
    MapMovements movements = const MapMovements(),
    bool clicks = true,
    FutureOr<void> Function(MapEventDoubleClick event)? onDoubleClick,
    FutureOr<void> Function(MapEventDragStart event)? onDragStart,
    bool drags = false,
    Widget Function(Widget map)? around,
    Widget child = const SizedBox.expand(),
  }) {
    final map = MapGestureDetector(
      target: target,
      handlers: MapGestureHandlers(
        gestures: gestures,
        movements: movements,
        toLngLat: (point) => Geographic(lon: point.dx, lat: point.dy),
        onClick: clicks ? events.add : null,
        onSecondaryClick: events.add,
        onLongClick: events.add,
        onDoubleClick: onDoubleClick,
        onDragStart: onDragStart ?? (drags ? events.add : null),
        onDrag: drags || onDragStart != null ? events.add : null,
        onDragEnd: drags || onDragStart != null ? events.add : null,
      ),
      child: child,
    );
    return tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: around?.call(map) ?? map,
      ),
    );
  }

  mln.GesturePointerDown lastDown() =>
      target.of<mln.GestureInputPointerDown>().last.value;

  group('pointers', () {
    testWidgets('a touch goes to the recognizer as raw pointers', (
      tester,
    ) async {
      await pumpMap(tester);
      final gesture = await tester.startGesture(_center);
      await gesture.moveBy(const Offset(20, 0));
      await gesture.up();
      final down = lastDown();
      expect(down.kind, mln.PointerKind.touch);
      expect(down.position, _center.toMln());
      expect(down.dragAction, mln.GestureDragAction.pan);
      expect(
        down.flags,
        mln.GesturePointerFlag.allowPinch | mln.GesturePointerFlag.allowTapDrag,
      );
      expect(
        target.of<mln.GestureInputPointerMove>().single.value.position,
        const Offset(420, 300).toMln(),
      );
      expect(target.of<mln.GestureInputPointerUp>(), hasLength(1));
    });

    testWidgets('the right mouse button rotates, the middle one is left out', (
      tester,
    ) async {
      await pumpMap(tester);
      final mouse = await tester.startGesture(
        _center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      expect(lastDown().dragAction, mln.GestureDragAction.rotate);
      expect(lastDown().kind, mln.PointerKind.mouse);
      expect(lastDown().flags, mln.GesturePointerFlag.none);
      final middle = await tester.startGesture(
        _center,
        kind: PointerDeviceKind.mouse,
        buttons: kMiddleMouseButton,
      );
      await middle.up();
      expect(target.of<mln.GestureInputPointerDown>(), hasLength(1));
    });

    testWidgets('no pointer goes to a recognizer that is not ready', (
      tester,
    ) async {
      target.ready = false;
      await pumpMap(tester);
      await tester.tapAt(_center);
      expect(target.inputs.whereType<mln.GestureInputPointerDown>(), isEmpty);
    });

    testWidgets('Shift and Ctrl reach the recognizer as modes', (tester) async {
      await pumpMap(tester, drags: true);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tapAt(_center, kind: PointerDeviceKind.mouse);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(
        target.of<mln.GestureInputModes>().single.value,
        mln.GestureMode.boxZoom,
      );
      // A drag that draws a box doesn't wait for onDragStart.
      expect(lastDown().dragAction, mln.GestureDragAction.pan);
      await tester.tapAt(_center, kind: PointerDeviceKind.mouse);
      expect(
        target.of<mln.GestureInputModes>().last.value,
        mln.GestureMode.none,
      );
    });

    testWidgets('the gestures and movements become the recognizer options', (
      tester,
    ) async {
      await pumpMap(
        tester,
        gestures: const MapGestures(pinch: PinchGesture(rotateThreshold: 3)),
        movements: const MapMovements(pitch: false),
      );
      final options = target.options!;
      expect(options.axes.pitch, isFalse);
      expect(options.axes.zoom, isTrue);
      expect(options.metrics.pinchRotateThreshold, 3);
      // The detector zooms on double taps itself.
      expect(options.gestures.doubleTap.enabled, isFalse);
    });
  });

  test('the options of each gesture reach the recognizer', () {
    final settings = mln
        .gestureResolveOptions(
          options: const MapGestures(
            pinch: PinchGesture(
              rotateDuringZoom: false,
              zoomAnchor: GestureAnchor.cameraCenter,
            ),
            doubleTapDrag: TapDragGesture(zoomPerPixel: 0.01),
            twoFingerTap: TapZoomGesture(zoomLevels: -2),
            secondaryDrag: SecondaryDragGesture(bearingPerPixel: 1),
            twoFingerDrag: TwoFingerDragGesture(pitchPerPixel: -1),
            boxZoom: BoxZoomGesture(duration: Duration(milliseconds: 250)),
          ).toMln(const MapMovements()),
        )
        .gestures;
    expect(settings.pinch.rotateDuringZoom, isFalse);
    expect(settings.pinch.zoomAnchor, mln.GestureAnchor.cameraCenter);
    expect(settings.pinch.pitchPerPx, -1);
    expect(settings.tapDrag.zoomPerPx, 0.01);
    expect(settings.twoFingerTap.zoomLevels, -2);
    expect(settings.drag.rotateBearingPerPx, 1);
    expect(settings.boxZoom.durationMs, 250);

    final off = mln
        .gestureResolveOptions(
          options: const MapGestures.none().toMln(const MapMovements()),
        )
        .gestures;
    expect(off.drag.pan, isFalse);
    for (final (gestures, pans) in [
      (const MapGestures.cooperative(), true),
      (const MapGestures.cooperative(mouseDrag: null), false),
    ]) {
      final options = mln.gestureResolveOptions(
        options: gestures.toMln(const MapMovements()),
      );
      expect(options.gestures.drag.pan, pans);
    }
    expect(
      [off.pinch.pan, off.pinch.zoom, off.pinch.rotate],
      [false, false, false],
    );
    expect(off.pinch.pitch, isFalse);
    expect(off.tapDrag.enabled, isFalse);
    expect(off.twoFingerTap.enabled, isFalse);
    expect(off.boxZoom.enabled, isFalse);

    final metrics = mln
        .gestureResolveOptions(
          options: const MapGestures(
            pinch: PinchGesture(zoomThreshold: 0.5),
            twoFingerDrag: TwoFingerDragGesture(slop: 6),
            metrics: GestureMetrics(
              touchSlop: 12,
              mouseSlop: 5,
              doubleTapSlop: 30,
              doubleTapInterval: Duration(milliseconds: 250),
              longPressDuration: Duration(milliseconds: 800),
            ),
          ).toMln(const MapMovements()),
        )
        .metrics;
    expect(metrics.touchSlop, 12);
    expect(metrics.pointerSlop, 5);
    expect(metrics.doubleTapSlop, 30);
    expect(metrics.doubleTapIntervalMs, 250);
    expect(metrics.longPressMs, 800);
    expect(metrics.pinchZoomThreshold, 0.5);
    expect(metrics.pinchPitchSlop, 6);
  });

  test('the standard gestures are the defaults of the recognizer', () {
    final defaults = mln.gestureResolveOptions().gestures;
    final standard = mln.gestureResolveOptions(
      options: const MapGestures().toMln(const MapMovements()),
    );
    expect(standard.gestures.drag, defaults.drag);
    expect(standard.gestures.pinch, defaults.pinch);
    expect(standard.gestures.tapDrag, defaults.tapDrag);
    expect(standard.gestures.twoFingerTap, defaults.twoFingerTap);
    expect(standard.gestures.boxZoom, defaults.boxZoom);
    expect(standard.metrics, mln.gestureResolveOptions().metrics);
    // The map zooms on a double tap itself, by the same levels.
    expect(standard.gestures.doubleTap.enabled, isFalse);
    expect(
      const MapGestures().doubleTap!.zoomLevels,
      defaults.doubleTap.zoomLevels,
    );
    expect(
      const MapGestures().doubleTap!.anchor.toMln(),
      defaults.doubleTap.anchor,
    );
  });

  group('arena', () {
    Widget inList(Widget map) => ListView(
      children: [
        SizedBox(height: 600, child: map),
        const SizedBox(height: 600),
      ],
    );

    testWidgets('the map keeps the pointers once its gesture starts', (
      tester,
    ) async {
      target.respond = (input) => mln.GestureResult(
        pointerGestureActive: input is mln.GestureInputPointerMove,
      );
      await pumpMap(tester, around: inList);
      await tester.timedDragFrom(
        _center,
        const Offset(0, -200),
        const Duration(milliseconds: 300),
      );
      expect(tester.getTopLeft(find.byType(MapGestureDetector)).dy, 0);
      expect(target.of<mln.GestureInputPointerCancel>(), isEmpty);
    });

    testWidgets('a scroll view takes the pointers that the map did not claim', (
      tester,
    ) async {
      await pumpMap(tester, around: inList);
      await tester.timedDragFrom(
        _center,
        const Offset(0, -200),
        const Duration(milliseconds: 300),
      );
      expect(
        tester.getTopLeft(find.byType(MapGestureDetector)).dy,
        lessThan(0),
      );
      expect(target.of<mln.GestureInputPointerCancel>(), hasLength(1));
    });
  });

  group('taps', () {
    testWidgets('a tap is a click at once while no double tap matters', (
      tester,
    ) async {
      await pumpMap(tester, gestures: const MapGestures(doubleTap: null));
      target.tick([mln.GestureEvent.tap(_tap(_center))]);
      expect((events.single as MapEventClick).screenPoint, _center);
      target.tick([mln.GestureEvent.singleTap(_tap(_center))]);
      expect(events, hasLength(1));
    });

    testWidgets('a click waits for the single tap while a double tap zooms', (
      tester,
    ) async {
      await pumpMap(tester);
      target.tick([mln.GestureEvent.tap(_tap(_center))]);
      expect(events, isEmpty);
      target.tick([mln.GestureEvent.singleTap(_tap(_center))]);
      expect(events.single, isA<MapEventClick>());
    });

    testWidgets('a tap of the right button is a secondary click', (
      tester,
    ) async {
      await pumpMap(tester);
      final mouse = await tester.startGesture(
        _center,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await mouse.up();
      final id = lastDown().id;
      target.tick([mln.GestureEvent.tap(_tap(_center, id: id))]);
      target.tick([mln.GestureEvent.singleTap(_tap(_center, id: id))]);
      expect(events.single, isA<MapEventSecondaryClick>());
    });

    testWidgets('a long press is a long click', (tester) async {
      await pumpMap(tester);
      target.tick([mln.GestureEvent.longPress(_tap(_center))]);
      expect(events.single, isA<MapEventLongClick>());
    });

    testWidgets('a double tap zooms in once onDoubleClick did not prevent it', (
      tester,
    ) async {
      final gate = Completer<void>();
      var prevent = false;
      await pumpMap(
        tester,
        onDoubleClick: (event) async {
          await gate.future;
          if (prevent) event.preventDefault();
        },
      );
      target.tick([mln.GestureEvent.doubleTap(_tap(_center))]);
      expect(target.of<mln.GestureInputDelta>(), isEmpty);
      gate.complete();
      await tester.pump();
      final zoom = target.of<mln.GestureInputDelta>().single.value;
      expect(zoom.zoom, 1);
      expect(zoom.discrete, isTrue);
      expect(zoom.anchor, _center.toMln());

      prevent = true;
      target.tick([mln.GestureEvent.doubleTap(_tap(_center))]);
      await tester.pump();
      expect(target.of<mln.GestureInputDelta>(), hasLength(1));
    });
  });

  group('drags', () {
    testWidgets('a drag that reports its events waits for onDragStart', (
      tester,
    ) async {
      final gate = Completer<void>();
      await pumpMap(
        tester,
        onDragStart: (event) async {
          events.add(event);
          await gate.future;
        },
      );
      final gesture = await tester.startGesture(_center);
      final id = lastDown().id;
      expect(lastDown().dragAction, mln.GestureDragAction.defer);
      await gesture.moveBy(const Offset(0, 20));
      target.tick([
        mln.GestureEvent.dragPending(
          mln.GestureDragPending(
            id: id,
            origin: _center.toMln(),
            position: const Offset(400, 320).toMln(),
          ),
        ),
      ]);
      expect((events.single as MapEventDragStart).screenPoint, _center);
      await gesture.moveBy(const Offset(0, 20));
      expect(events.last, isA<MapEventDrag>());
      expect(target.of<mln.GestureInputDragDecision>(), isEmpty);
      gate.complete();
      await tester.pump();
      expect(
        target.of<mln.GestureInputDragDecision>().single.value,
        mln.GestureDragDecision(id: id),
      );
      await gesture.up();
      expect(
        (events.last as MapEventDragEnd).screenPoint,
        const Offset(400, 340),
      );
    });

    testWidgets('a prevented drag leaves the map, and its pinch too', (
      tester,
    ) async {
      await pumpMap(tester, onDragStart: (event) => event.preventDefault());
      final first = await tester.startGesture(_center);
      final id = lastDown().id;
      target.tick([
        mln.GestureEvent.dragPending(
          mln.GestureDragPending(id: id, origin: _center.toMln()),
        ),
      ]);
      expect(
        target.of<mln.GestureInputDragDecision>().single.value.dragAction,
        mln.GestureDragAction.none,
      );
      // A second finger ends the drag and doesn't pinch.
      final second = await tester.startGesture(const Offset(500, 300));
      expect(events.last, isA<MapEventDragEnd>());
      expect(lastDown().dragAction, mln.GestureDragAction.none);
      expect(lastDown().flags, mln.GesturePointerFlag.none);
      await first.up();
      await second.up();
      // The next touch moves the map again.
      await tester.tapAt(_center);
      expect(lastDown().dragAction, mln.GestureDragAction.defer);
    });

    testWidgets('a drag without listeners pans right away', (tester) async {
      await pumpMap(tester);
      await tester.tapAt(_center);
      expect(lastDown().dragAction, mln.GestureDragAction.pan);
    });
  });

  group('deltas', () {
    testWidgets('a scroll wheel zooms in discrete steps', (tester) async {
      await pumpMap(tester);
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: _center,
          scrollDelta: Offset(0, -450),
        ),
      );
      final step = target.of<mln.GestureInputDelta>().single.value;
      expect(step.discrete, isTrue);
      expect(step.zoom, closeTo(1, 1e-9));
      expect(step.anchor, _center.toMln());
    });

    testWidgets('a scroll wheel over a map in a list zooms only the map', (
      tester,
    ) async {
      await pumpMap(
        tester,
        around: (map) => ListView(
          children: [
            SizedBox(height: 600, child: map),
            const SizedBox(height: 600),
          ],
        ),
      );
      await tester.sendEventToBinding(
        const PointerScrollEvent(position: _center, scrollDelta: Offset(0, 90)),
      );
      await tester.pump();
      expect(target.of<mln.GestureInputDelta>(), hasLength(1));
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels,
        0,
      );
    });

    testWidgets('keys move a map that a click focused', (tester) async {
      await pumpMap(tester);
      await tester.tapAt(_center, kind: PointerDeviceKind.mouse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.equal);
      final steps = target.of<mln.GestureInputDelta>().map((d) => d.value);
      expect(steps.first.pan, const Offset(100, 0).toMln());
      expect(steps.last.zoom, 1);
      expect(steps.every((step) => step.discrete), isTrue);
    });

    testWidgets('the keyboard switch turns keys off', (tester) async {
      await pumpMap(tester, gestures: const MapGestures(keyboard: null));
      await tester.tapAt(_center, kind: PointerDeviceKind.mouse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      expect(target.of<mln.GestureInputDelta>(), isEmpty);
    });
  });

  for (final keyboard in [true, false]) {
    testWidgets('the box of a box zoom shows, and Escape stops it '
        '(keyboard: $keyboard)', (tester) async {
      await pumpMap(
        tester,
        gestures: MapGestures(
          keyboard: keyboard ? const KeyboardGesture() : null,
        ),
      );
      final mouse = await tester.startGesture(
        _center,
        kind: PointerDeviceKind.mouse,
      );
      target.onResult?.call(
        mln.GestureResult(
          boxZoomActive: true,
          boxZoom: const mln.ScreenBox(
            min: mln.ScreenPoint(x: 100, y: 100),
            max: mln.ScreenPoint(x: 200, y: 150),
          ),
        ),
      );
      await tester.pump();
      final box = find.byType(DecoratedBox);
      expect(tester.getRect(box), const Rect.fromLTRB(100, 100, 200, 150));
      target.respond = (_) => mln.GestureResult();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(target.of<mln.GestureInputPointerCancel>(), hasLength(1));
      expect(box, findsNothing);
      // The rest of the drag does nothing.
      final moves = target.of<mln.GestureInputPointerMove>().length;
      await mouse.moveBy(const Offset(100, 100));
      expect(target.of<mln.GestureInputPointerMove>(), hasLength(moves));
      await mouse.up();
      expect(target.of<mln.GestureInputPointerUp>(), isEmpty);
      // The box gives the focus back.
      if (!keyboard) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        expect(target.of<mln.GestureInputDelta>(), isEmpty);
      }
    });
  }

  group('cursor', () {
    MouseCursor cursor() =>
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1)!;

    Future<TestGesture> hover(WidgetTester tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: _center);
      addTearDown(mouse.removePointer);
      await tester.pump();
      return mouse;
    }

    testWidgets('a map that pans shows grab, and grabbing while pressed', (
      tester,
    ) async {
      await pumpMap(tester);
      final mouse = await hover(tester);
      expect(cursor(), SystemMouseCursors.grab);
      await mouse.down(_center);
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);
      await mouse.up();
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grab);
    });

    testWidgets('a map that cannot pan keeps the default cursor', (
      tester,
    ) async {
      await pumpMap(tester, movements: const MapMovements(pan: false));
      final mouse = await hover(tester);
      expect(cursor(), SystemMouseCursors.basic);
      await mouse.down(_center);
      await tester.pump();
      expect(cursor(), SystemMouseCursors.basic);
      await mouse.up();
    });

    testWidgets('a cooperative map shows grab while its mouse drag pans', (
      tester,
    ) async {
      await pumpMap(tester, gestures: const MapGestures.cooperative());
      await hover(tester);
      expect(cursor(), SystemMouseCursors.grab);
      await pumpMap(
        tester,
        gestures: const MapGestures.cooperative(mouseDrag: null),
      );
      await tester.pump();
      expect(cursor(), SystemMouseCursors.basic);
    });

    testWidgets('a feature drag shows grabbing on a map that cannot pan', (
      tester,
    ) async {
      target.respond = (input) => mln.GestureResult(
        events: [
          if (input is mln.GestureInputPointerMove)
            mln.GestureEvent.dragPending(
              mln.GestureDragPending(
                id: input.value.id,
                origin: _center.toMln(),
              ),
            ),
        ],
      );
      await pumpMap(
        tester,
        movements: const MapMovements(pan: false),
        onDragStart: (event) => event.preventDefault(),
      );
      final mouse = await hover(tester);
      await mouse.down(_center);
      await mouse.moveBy(const Offset(10, 0));
      await tester.pump();
      expect(cursor(), SystemMouseCursors.grabbing);
      await mouse.up();
      await tester.pump();
      expect(cursor(), SystemMouseCursors.basic);
    });

    testWidgets('the cursor of a widget on the map wins', (tester) async {
      await pumpMap(
        tester,
        child: const MouseRegion(
          cursor: SystemMouseCursors.click,
          child: SizedBox.expand(),
        ),
      );
      await hover(tester);
      expect(cursor(), SystemMouseCursors.click);
    });
  });

  group('cooperative', () {
    const cooperative = MapGestures.cooperative();

    Widget inList(Widget map) => ListView(
      children: [
        SizedBox(height: 600, child: map),
        const SizedBox(height: 600),
      ],
    );

    double scrolled(WidgetTester tester) =>
        tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

    testWidgets('a lone touch does not pan, a second one pinches', (
      tester,
    ) async {
      await pumpMap(tester, gestures: cooperative);
      final first = await tester.startGesture(_center);
      expect(lastDown().dragAction, mln.GestureDragAction.none);
      expect(
        lastDown().flags & mln.GesturePointerFlag.allowPinch,
        mln.GesturePointerFlag.allowPinch,
      );
      final second = await tester.startGesture(_center + const Offset(50, 0));
      expect(lastDown().dragAction, mln.GestureDragAction.pan);
      await first.up();
      await second.up();
      // A mouse drags as always.
      final mouse = await tester.startGesture(
        _center,
        kind: PointerDeviceKind.mouse,
      );
      expect(lastDown().dragAction, mln.GestureDragAction.pan);
      await mouse.up();
    });

    testWidgets('a one-finger drag scrolls the page and shows the hint', (
      tester,
    ) async {
      await pumpMap(tester, gestures: cooperative, around: inList);
      await tester.timedDragFrom(
        _center,
        const Offset(0, -200),
        const Duration(milliseconds: 300),
      );
      await tester.pump();
      expect(scrolled(tester), greaterThan(0));
      expect(find.text('Use two fingers to move the map'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Use two fingers to move the map'), findsNothing);
    });

    testWidgets('a second finger hides the hint', (tester) async {
      await pumpMap(tester, gestures: cooperative);
      final first = await tester.startGesture(_center);
      await first.moveBy(const Offset(0, -20));
      await tester.pump();
      expect(find.text('Use two fingers to move the map'), findsOneWidget);
      final second = await tester.startGesture(_center + const Offset(50, 0));
      await tester.pumpAndSettle();
      expect(find.text('Use two fingers to move the map'), findsNothing);
      await first.up();
      await second.up();
    });

    testWidgets('a plain wheel scrolls the page, Ctrl + wheel zooms', (
      tester,
    ) async {
      await pumpMap(tester, gestures: cooperative, around: inList);
      await tester.sendEventToBinding(
        const PointerScrollEvent(position: _center, scrollDelta: Offset(0, 90)),
      );
      await tester.pump();
      expect(target.of<mln.GestureInputDelta>(), isEmpty);
      expect(scrolled(tester), 90);
      expect(find.text('Use Ctrl + scroll to zoom the map'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendEventToBinding(
        const PointerScrollEvent(
          position: Offset(400, 200),
          scrollDelta: Offset(0, -90),
        ),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(target.of<mln.GestureInputDelta>(), hasLength(1));
      expect(scrolled(tester), 90);
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('the hint takes its text and builder', (tester) async {
      await pumpMap(
        tester,
        gestures: MapGestures.cooperative(
          scrollWheelHint: 'Zoom with Ctrl',
          hintBuilder: (context, hint, text) => Text('$hint: $text'),
        ),
      );
      await tester.sendEventToBinding(
        const PointerScrollEvent(position: _center, scrollDelta: Offset(0, 90)),
      );
      await tester.pump();
      expect(
        find.text('${CooperativeHint.scrollWheel}: Zoom with Ctrl'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('a new hint builder shows without new options', (tester) async {
      Future<void> pump(String label) => pumpMap(
        tester,
        gestures: MapGestures.cooperative(
          hintBuilder: (context, hint, text) => Text('$label: $text'),
        ),
      );
      await pump('first');
      await pump('second');
      await tester.sendEventToBinding(
        const PointerScrollEvent(position: _center, scrollDelta: Offset(0, 90)),
      );
      await tester.pump();
      expect(
        find.text('second: Use Ctrl + scroll to zoom the map'),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });

    testWidgets('a trackpad scroll shows the hint, Cmd + scroll zooms', (
      tester,
    ) async {
      await pumpMap(tester, gestures: cooperative);
      final pad = TestPointer(1, PointerDeviceKind.trackpad);
      Future<void> scroll() async {
        await tester.sendEventToBinding(pad.panZoomStart(_center));
        for (var i = 1; i <= 5; i++) {
          await tester.sendEventToBinding(
            pad.panZoomUpdate(_center, pan: Offset(0, -10.0 * i)),
          );
        }
        await tester.sendEventToBinding(pad.panZoomEnd());
      }

      await scroll();
      await tester.pump();
      expect(target.of<mln.GestureInputDelta>(), isEmpty);
      expect(find.text('Use Ctrl + scroll to zoom the map'), findsOneWidget);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await scroll();
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      final deltas = target
          .of<mln.GestureInputDelta>()
          .map((input) => input.value)
          .toList();
      expect(deltas, hasLength(5));
      for (final delta in deltas) {
        expect(delta.pan, Offset.zero.toMln());
        // Fingers that move up zoom out, as a wheel that scrolls down.
        expect(delta.zoom, closeTo(-10 / 450, 1e-9));
      }
      await tester.pumpAndSettle(const Duration(seconds: 2));
    });
  });

  test('the hint texts', () {
    const gesture = CooperativeGestures(scrollWheelHint: 'Zoom');
    expect(
      gesture.textOf(CooperativeHint.touch),
      'Use two fingers to move the map',
    );
    expect(gesture.textOf(CooperativeHint.scrollWheel), 'Zoom');
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    expect(
      const CooperativeGestures().textOf(CooperativeHint.scrollWheel),
      'Use ⌘ + scroll to zoom the map',
    );
  });

  test('the hint builder is not part of the options value', () {
    Widget a(BuildContext context, CooperativeHint hint, String text) =>
        const SizedBox();
    Widget b(BuildContext context, CooperativeHint hint, String text) =>
        const SizedBox();
    expect(
      MapGestures.cooperative(hintBuilder: a),
      MapGestures.cooperative(hintBuilder: b),
    );
  });

  test('metrics that the recognizer rejects are asserted', () {
    expect(
      () => const MapGestures(
        metrics: GestureMetrics(longPressDuration: Duration.zero),
      ).toMln(const MapMovements()),
      throwsAssertionError,
    );
    expect(
      () => const MapGestures(
        metrics: GestureMetrics(doubleTapInterval: Duration(milliseconds: -5)),
      ).toMln(const MapMovements()),
      throwsAssertionError,
    );
  });

  test('wheel pixels scale by the pixel ratio on the web but on macOS', () {
    expect(
      MapGestureDetector.wheelPixelScale(
        isWeb: true,
        platform: TargetPlatform.windows,
        devicePixelRatio: 2,
      ),
      2,
    );
    expect(
      MapGestureDetector.wheelPixelScale(
        isWeb: true,
        platform: TargetPlatform.macOS,
        devicePixelRatio: 2,
      ),
      1,
    );
  });
}
