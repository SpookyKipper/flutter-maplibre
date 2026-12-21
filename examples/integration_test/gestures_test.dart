import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre/maplibre.dart';

import 'shared/test_map.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runTests();
}

MapOptions _options({
  MapGestures gestures = const MapGestures(),
  double bearing = 0,
  CameraMomentum momentum = const CameraMomentum(),
}) => offlineOptions(
  center: const Geographic(lon: 10, lat: 50),
  gestures: gestures,
  bearing: bearing,
  momentum: momentum,
);

/// Drags with the mouse from [from] by [step] ten times, holding [buttons].
Future<void> _mouseDrag(
  WidgetTester tester,
  Offset from,
  Offset step, {
  int buttons = kSecondaryMouseButton,
}) async {
  final gesture = await tester.startGesture(
    from,
    kind: PointerDeviceKind.mouse,
    buttons: buttons,
  );
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(step);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
}

/// Waits [duration] of real time without giving up the thread, so that no
/// frame comes in between. It busy-waits rather than calling `sleep`, which
/// `dart:io` lacks on web, where this file compiles too, and which on
/// Windows rounds up to the 15.6 ms timer tick.
void _spin(Duration duration) {
  final clock = Stopwatch()..start();
  while (clock.elapsed < duration) {}
}

/// Expects [actual] at the camera [expected].
void _expectCamera(CameraPosition actual, CameraPosition expected) {
  expect(actual.center.lon, closeTo(expected.center.lon, 1e-6));
  expect(actual.center.lat, closeTo(expected.center.lat, 1e-6));
  expect(actual.zoom, closeTo(expected.zoom, 1e-6));
  expect(actual.bearing, closeTo(expected.bearing, 1e-6));
  expect(actual.pitch, closeTo(expected.pitch, 1e-6));
}

/// The signed bearing change from [before] to [after], in (-180, 180].
double _turned(CameraPosition before, CameraPosition after) {
  final delta = (after.bearing - before.bearing) % 360;
  return delta > 180 ? delta - 360 : delta;
}

void runTests() {
  group('gestures', () {
    testWidgets('drag pans the map', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      final since = map.events.length;
      await tester.dragFrom(map.toGlobal(map.center), const Offset(-200, 0));
      final after = await map.waitForCamera(
        (camera) => camera.center.lon > before.center.lon + 1,
      );
      expect(after.zoom, closeTo(before.zoom, 0.01));
      final start = await map.waitForEvent<MapEventCameraMoveStart>(
        since: since,
      );
      expect(start.reason, CameraChangeReason.gesture);
      final end = await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(end.movements, {CameraMovement.pan});
      expect(
        map.events.skip(since).whereType<MapEventCameraMove>().last.movements,
        {CameraMovement.pan},
      );
    });

    testWidgets('a drag during a camera animation reports a gesture start', (
      tester,
    ) async {
      // UserLocationLayer stops tracking on this event, while its camera
      // animation still runs.
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      final animation = map.controller.animateCamera(
        const CameraUpdate.position(center: Geographic(lon: 20, lat: 50)),
        animation: const CameraAnimation.fly(duration: Duration(seconds: 10)),
      );
      final programmatic = await map.waitForEvent<MapEventCameraMoveStart>(
        since: since,
      );
      expect(programmatic.reason, CameraChangeReason.programmatic);
      final afterStart = map.events.length;
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      for (var i = 0; i < 5; i++) {
        await gesture.moveBy(const Offset(-20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      final start = await map.waitForEvent<MapEventCameraMoveStart>(
        since: afterStart,
      );
      expect(start.reason, CameraChangeReason.gesture);
      await gesture.up();
      expect(await animation, CameraAnimationResult.cancelled);
    });

    testWidgets('pan momentum continues after release and tap stops it', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final beforeDrag = map.controller.getCamera();
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      await gesture.moveBy(
        const Offset(-60, 0),
        timeStamp: const Duration(milliseconds: 16),
      );
      await tester.pump(const Duration(milliseconds: 16));
      final afterFirstMove = await map.waitForCamera(
        (camera) => camera.center.lon > beforeDrag.center.lon + 0.001,
      );
      await gesture.moveBy(
        const Offset(-60, 0),
        timeStamp: const Duration(milliseconds: 32),
      );
      final afterSecondMove = await map.waitForCamera(
        (camera) => camera.center.lon > afterFirstMove.center.lon + 0.001,
      );
      final finalMoveLon =
          afterSecondMove.center.lon +
          (afterSecondMove.center.lon - afterFirstMove.center.lon);
      await gesture.moveBy(
        const Offset(-60, 0),
        timeStamp: const Duration(milliseconds: 48),
      );
      await gesture.up(timeStamp: const Duration(milliseconds: 49));

      final afterRelease = await map.waitForCamera(
        (camera) => camera.center.lon > finalMoveLon + 0.001,
      );
      final whileFlinging = await map.waitForCamera(
        (camera) => camera.center.lon > afterRelease.center.lon,
      );
      expect(whileFlinging.center.lon, greaterThan(afterRelease.center.lon));

      await tester.tapAt(map.toGlobal(map.center));
      final afterTap = map.controller.getCamera();
      await tester.pump(const Duration(milliseconds: 200));
      final settled = map.controller.getCamera();
      expect(settled.center.lon, closeTo(afterTap.center.lon, 1e-6));
      expect(settled.center.lat, closeTo(afterTap.center.lat, 1e-6));
    }, skip: kIsWeb);

    testWidgets('a fast drag without pan momentum stops with the finger', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: _options(momentum: const CameraMomentum.none()),
      );
      final location = map.controller.getCamera().center;
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      for (var i = 1; i <= 3; i++) {
        await gesture.moveBy(
          const Offset(-60, 0),
          timeStamp: Duration(milliseconds: 16 * i),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up(timeStamp: const Duration(milliseconds: 49));
      // The location under the finger stays where the finger lifted.
      await map.pumpUntil(
        () =>
            (map.controller.toScreenLocation(location).dx -
                    (map.center.dx - 180))
                .abs() <
            2,
        reason: () =>
            'location at ${map.controller.toScreenLocation(location)}',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await map.waitForLatestFrame();
      expect(
        map.controller.toScreenLocation(location).dx,
        closeTo(map.center.dx - 180, 2),
      );
    });

    testWidgets('a drag held still before release ends its move', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      for (var i = 1; i <= 3; i++) {
        await gesture.moveBy(
          const Offset(-40, 0),
          timeStamp: Duration(milliseconds: 16 * i),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      // Held still, so that the release doesn't glide and no camera change
      // follows it: only the map's motion event ends the move.
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await tester.pump();
      await gesture.up(timeStamp: const Duration(milliseconds: 400));
      final end = await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(end.reason, CameraChangeReason.gesture);
      expect(map.controller.isCameraMoving, isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
      final events = map.events.skip(since);
      expect(events.whereType<MapEventCameraMoveStart>().map((e) => e.reason), [
        CameraChangeReason.gesture,
      ]);
      expect(events.whereType<MapEventCameraMoveEnd>().map((e) => e.reason), [
        CameraChangeReason.gesture,
      ]);
    });

    testWidgets('pinch zoom and rotation continue after release', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      final since = map.events.length;
      // Away from the center, where the previous test tapped, so that the
      // first finger isn't a double tap.
      final center = map.toGlobal(map.center - const Offset(0, 150));
      var radius = 40.0;
      var angle = 0.0;
      Offset finger(double sign) =>
          center + Offset(cos(angle), sin(angle)) * radius * sign;
      final a = await tester.createGesture();
      final b = await tester.createGesture();
      await a.down(finger(-1));
      await b.down(finger(1));
      // Enough steps that the fling speed is measured after the recognizer
      // has accepted the gesture, which takes a few moves. The recognizer
      // stamps each pointer event with its own clock, not the event's
      // timeStamp, and reads a pause of more than 40 ms between moves as a
      // stop. A slow runner can take longer than that to pump a frame, so
      // the moves come 16 ms of real time apart without a frame between
      // them, and the fingers lift right after the last one.
      const steps = 20;
      const grow = 1.04;
      const turn = 0.05;
      for (var i = 0; i < steps; i++) {
        _spin(const Duration(milliseconds: 16));
        radius *= grow;
        angle += turn;
        await a.moveTo(finger(-1));
        await b.moveTo(finger(1));
      }
      await a.up();
      await b.up();

      // Past what the fingers did themselves, less the twist below the
      // rotation threshold: 25 px along a circle of at least 40 px. The
      // moves come at a fixed real-time pace, so the fling speed doesn't
      // depend on the runner.
      final pinched = steps * log(grow) / ln2;
      final twisted =
          steps * turn * 180 / pi -
          const PinchGesture().rotateThreshold / 40 * 180 / pi;
      final flung = await map.waitForCamera(
        (camera) =>
            camera.zoom > before.zoom + pinched + 0.05 &&
            _turned(before, camera) < -twisted - 5,
      );
      final end = await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(end.camera.zoom, greaterThanOrEqualTo(flung.zoom));
      expect(
        end.movements,
        containsAll([CameraMovement.zoom, CameraMovement.rotate]),
      );
      expect(end.movements, isNot(contains(CameraMovement.pitch)));
      // The pinch and its fling are one move, which ends where the camera
      // stays.
      await Future<void>.delayed(const Duration(milliseconds: 500));
      await tester.pump();
      final events = map.events.skip(since);
      expect(events.whereType<MapEventCameraMoveStart>(), hasLength(1));
      expect(events.whereType<MapEventCameraMoveEnd>(), hasLength(1));
      _expectCamera(end.camera, map.controller.getCamera());
    }, skip: kIsWeb);

    testWidgets('a camera animation during a fling is a move of its own', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      final since = map.events.length;
      // As in the pan momentum test, each move is shown before the next, so
      // that the release flings.
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      var lon = before.center.lon;
      for (var i = 1; i <= 3; i++) {
        await gesture.moveBy(
          const Offset(-60, 0),
          timeStamp: Duration(milliseconds: 16 * i),
        );
        await tester.pump(const Duration(milliseconds: 16));
        if (i == 3) break;
        final moved = await map.waitForCamera(
          (camera) => camera.center.lon > lon + 0.001,
        );
        lon = moved.center.lon;
      }
      await gesture.up(timeStamp: const Duration(milliseconds: 49));

      // Right away, while the fling runs.
      final result = await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.position(zoom: 6),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 200),
          ),
        ),
        reason: 'animateCamera',
      );
      expect(result, CameraAnimationResult.completed);
      final end = await map.waitForEvent<MapEventCameraMoveEnd>(
        since: since,
        where: (event) => event.reason == CameraChangeReason.programmatic,
      );
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await tester.pump();
      final events = map.events.skip(since);
      expect(events.whereType<MapEventCameraMoveStart>().map((e) => e.reason), [
        CameraChangeReason.gesture,
        CameraChangeReason.programmatic,
      ]);
      expect(events.whereType<MapEventCameraMoveEnd>().map((e) => e.reason), [
        CameraChangeReason.gesture,
        CameraChangeReason.programmatic,
      ]);
      _expectCamera(end.camera, map.controller.getCamera());
    }, skip: kIsWeb);

    testWidgets('a drag is reported where it starts and ends', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      await tester.dragFrom(map.toGlobal(map.center), const Offset(-200, 0));
      final end = await map.waitForEvent<MapEventDragEnd>(since: since);
      final start = map.events
          .skip(since)
          .whereType<MapEventDragStart>()
          .single;
      expect(start.screenPoint, map.center);
      expect(end.screenPoint.dx, closeTo(map.center.dx - 200, 1));
      expect(map.events.skip(since).whereType<MapEventDrag>(), isNotEmpty);
    });

    testWidgets('a drag at maxBounds rubber-bands and moves with the pointer', (
      tester,
    ) async {
      await _dragAtBounds(tester, _atEastBound(zoom: 6, bounds: _bounds));
    });

    testWidgets('a drag at maxBounds of a zoomed in globe style', (
      tester,
    ) async {
      // A globe style that is zoomed in is drawn in Mercator, which keeps
      // to maxBounds on web too.
      await _dragAtBounds(
        tester,
        _atEastBound(
          zoom: 14,
          bounds: const GeoBox(west: -1, south: -1, east: 1, north: 1),
          style: _globeStyle,
        ),
      );
    });

    testWidgets('a fling towards maxBounds keeps the map at the bounds', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: _atEastBound(zoom: 6, bounds: _bounds),
      );
      await map.waitForLatestFrame();
      final atEdge = map.controller.getCamera();
      await tester.flingFrom(
        map.toGlobal(Offset(map.size.width - 150, map.center.dy)),
        const Offset(-120, 0),
        2000,
      );
      await tester.pump(const Duration(seconds: 1));
      await map.waitForLatestFrame();
      expect(
        map.controller.getCamera().center.lon,
        closeTo(atEdge.center.lon, 0.01),
      );
    });

    testWidgets('scroll zoom at maxBounds keeps the location under the '
        'pointer', (tester) async {
      final map = await pumpMap(
        tester,
        options: _atEastBound(zoom: 6, bounds: _bounds),
      );
      await map.waitForLatestFrame();
      final before = map.controller.getCamera();
      final at = Offset(map.size.width - 150, map.center.dy);
      final location = map.controller.toLngLat(at);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(map.toGlobal(at)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -450)));
      await map.waitForCamera((camera) => camera.zoom > before.zoom + 0.5);
      await tester.pump(const Duration(milliseconds: 500));
      await map.waitForLatestFrame();
      final shown = map.controller.toScreenLocation(location);
      expect(shown.dx, closeTo(at.dx, 2));
      expect(shown.dy, closeTo(at.dy, 2));
    });

    testWidgets('disabled gestures leave the camera alone', (tester) async {
      final map = await pumpMap(
        tester,
        options: _options(gestures: const MapGestures.none()),
      );
      final before = map.controller.getCamera();
      await tester.dragFrom(map.toGlobal(map.center), const Offset(-200, 0));
      await tester.pump(const Duration(milliseconds: 500));
      final after = map.controller.getCamera();
      expect(after.center.lon, closeTo(before.center.lon, 1e-6));
      expect(after.zoom, closeTo(before.zoom, 1e-6));
    });

    testWidgets('scroll wheel zooms the map', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(map.toGlobal(map.center)));
      // 450 CSS px is one zoom level, as in MapLibre GL JS. The test sends
      // logical pixels, which Flutter web would have divided by the device
      // pixel ratio.
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -450)));
      final levels = kIsWeb && defaultTargetPlatform != TargetPlatform.macOS
          ? tester.view.devicePixelRatio
          : 1.0;
      // The step eases in.
      final after = await map.waitForCamera(
        (camera) => camera.zoom > before.zoom + levels - 0.05,
      );
      expect(after.zoom, closeTo(before.zoom + levels, 0.05));
    });

    testWidgets('a scroll step during an animation starts its own move', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      final animation = map.controller.animateCamera(
        const CameraUpdate.position(center: Geographic(lon: 20, lat: 50)),
        animation: const CameraAnimation.ease(duration: Duration(seconds: 5)),
      );
      final appStart = await map.waitForEvent<MapEventCameraMoveStart>(
        since: since,
      );
      expect(appStart.reason, CameraChangeReason.programmatic);
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(pointer.hover(map.toGlobal(map.center)));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, -450)));
      expect(await animation, CameraAnimationResult.cancelled);
      final appEnd = await map.waitForEvent<MapEventCameraMoveEnd>(
        since: since,
      );
      expect(appEnd.reason, CameraChangeReason.programmatic);
      expect(appEnd.movements, isNot(contains(CameraMovement.zoom)));
      final afterAppEnd = map.events.indexOf(appEnd) + 1;
      final stepStart = await map.waitForEvent<MapEventCameraMoveStart>(
        since: afterAppEnd,
      );
      expect(stepStart.reason, CameraChangeReason.gesture);
      final stepEnd = await map.waitForEvent<MapEventCameraMoveEnd>(
        since: afterAppEnd,
      );
      expect(stepEnd.movements, contains(CameraMovement.zoom));
    });

    testWidgets('double tap zooms in and is reported', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      final since = map.events.length;
      await tester.tapAt(map.toGlobal(map.center));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(map.toGlobal(map.center));
      await map.waitForCamera((camera) => camera.zoom > before.zoom + 0.9);
      final event = await map.waitForEvent<MapEventDoubleClick>(since: since);
      expect(event.point.lon, closeTo(10, 0.5));
      expect(event.point.lat, closeTo(50, 0.5));
      expect(map.events.skip(since).whereType<MapEventClick>(), isEmpty);
    });

    testWidgets('click reports its location', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      final point = map.center + const Offset(40, -30);
      await tester.tapAt(map.toGlobal(point));
      // A single tap waits out the double tap timeout.
      final click = await map.waitForEvent<MapEventClick>(since: since);
      expect(click.screenPoint.dx, closeTo(point.dx, 1));
      expect(click.screenPoint.dy, closeTo(point.dy, 1));
      final expected = map.controller.toLngLat(point);
      expect(click.point.lon, closeTo(expected.lon, 1e-3));
      expect(click.point.lat, closeTo(expected.lat, 1e-3));
    });

    testWidgets('long press is reported', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      await tester.longPressAt(map.toGlobal(map.center));
      final event = await map.waitForEvent<MapEventLongClick>(since: since);
      expect(event.point.lon, closeTo(10, 0.5));
    });

    testWidgets('secondary click is reported', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      await tester.tapAt(
        map.toGlobal(map.center),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      final event = await map.waitForEvent<MapEventSecondaryClick>(
        since: since,
      );
      expect(event.point.lat, closeTo(50, 0.5));
    });

    testWidgets('right drag turns the map', (tester) async {
      // Away from north, whose detent slows the turn.
      final map = await pumpMap(tester, options: _options(bearing: 90));
      final before = map.controller.getCamera();
      await _mouseDrag(
        tester,
        map.toGlobal(map.center + const Offset(0, 100)),
        const Offset(5, 0),
      );
      // 50 px at the recognizer's 0.5 degrees per pixel.
      final after = await map.waitForCamera(
        (camera) => (_turned(before, camera) - 25).abs() < 2,
      );
      expect(after.pitch, closeTo(before.pitch, 0.01));
      final move = map.events.whereType<MapEventCameraMove>().last;
      expect(move.reason, CameraChangeReason.gesture);
      expect(move.movements, {CameraMovement.rotate});
    });

    testWidgets('a slow turn that ends close to north snaps to north', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final since = map.events.length;
      final gesture = await tester.startGesture(
        map.toGlobal(map.center + const Offset(0, 100)),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      // 8 px at 0.5 degrees per pixel, too slow to glide.
      for (var i = 0; i < 8; i++) {
        await gesture.moveBy(const Offset(1, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      double fromNorth(CameraPosition camera) =>
          (camera.bearing + 180) % 360 - 180;
      final turned = fromNorth(map.controller.getCamera());
      await gesture.up();
      // Within 7°, close enough to snap.
      expect(turned, inExclusiveRange(0.5, 7));
      await map.waitForCamera((camera) => fromNorth(camera).abs() < 1e-3);
      await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      // The snap is part of the gesture's move.
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        map.events
            .skip(since)
            .whereType<MapEventCameraMoveStart>()
            .map((event) => event.reason),
        [CameraChangeReason.gesture],
      );
    });

    testWidgets('a turn across north reports the north notch', (tester) async {
      final map = await pumpMap(tester, options: _options(bearing: 350));
      final since = map.events.length;
      await _mouseDrag(
        tester,
        map.toGlobal(map.center + const Offset(0, 100)),
        const Offset(5, 0),
      );
      final notch = await map.waitForEvent<MapEventCameraNotch>(since: since);
      expect(notch.axis, CameraAxis.bearing);
      expect(notch.value, closeTo(0, 1e-6));
      expect(notch.kind, 0);
      expect(notch.momentum, isFalse);
    });

    testWidgets('right drag up tilts', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      await _mouseDrag(tester, map.toGlobal(map.center), const Offset(0, -5));
      // 50 px at 0.5 degrees per pixel.
      final after = await map.waitForCamera(
        (camera) => (camera.pitch - before.pitch - 25).abs() < 2,
      );
      expect(_turned(before, after), closeTo(0, 0.01));
    });

    testWidgets('ctrl and left drag rotates instead of panning', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options(bearing: 90));
      final before = map.controller.getCamera();
      await simulateKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await _mouseDrag(
        tester,
        map.toGlobal(map.center + const Offset(0, 100)),
        const Offset(5, 0),
        buttons: kPrimaryMouseButton,
      );
      await simulateKeyUpEvent(LogicalKeyboardKey.controlLeft);
      final after = await map.waitForCamera(
        (camera) => (_turned(before, camera) - 25).abs() < 2,
      );
      expect(after.center.lon, closeTo(before.center.lon, 0.01));
      expect(after.center.lat, closeTo(before.center.lat, 0.01));
    });
  });
}

const _bounds = GeoBox(west: -30, south: -30, east: 30, north: 30);

/// A style that sets the globe projection and renders offline.
final String _globeStyle = jsonEncode({
  ...jsonDecode(offlineStyle) as Map<String, Object?>,
  'projection': {'type': 'globe'},
});

/// Options of a map at [zoom] whose center is at the east edge of [bounds].
MapOptions _atEastBound({
  required double zoom,
  required GeoBox bounds,
  String? style,
}) => MapOptions(
  style: MapStyle.json(style ?? offlineStyle),
  maxBounds: bounds,
  initCamera: CameraUpdate.position(
    center: Geographic(lon: bounds.east, lat: 0),
    zoom: zoom,
  ),
);

/// Drags a map at the east edge of its bounds outwards, past the bounds,
/// where it rubber-bands and springs back once released, then inwards,
/// where it follows the pointer.
Future<void> _dragAtBounds(WidgetTester tester, MapOptions options) async {
  final map = await pumpMap(tester, options: options);
  await map.waitForLatestFrame();
  final atEdge = map.controller.getCamera();
  final metersPerPixel = map.controller.getMetersPerPixelAtLatitude(0);
  final degreesPerPixel = metersPerPixel / 111320;
  final tolerance = 2 * degreesPerPixel;
  final from = Offset(map.size.width - 150, map.center.dy);
  final outwards = await tester.startGesture(map.toGlobal(from));
  for (var i = 0; i < 5; i++) {
    await outwards.moveBy(const Offset(-20, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await map.waitForLatestFrame();
  // The map went past the bounds by less than the pointer moved, and
  // didn't jump inwards.
  final overscroll = map.controller.getCamera().center.lon - atEdge.center.lon;
  expect(overscroll, inExclusiveRange(-tolerance, 100 * degreesPerPixel));
  await outwards.up();
  await map.waitForCamera(
    (camera) => (camera.center.lon - atEdge.center.lon).abs() < tolerance,
  );
  await tester.pump(const Duration(milliseconds: 500));
  await map.waitForLatestFrame();
  final location = map.controller.toLngLat(from);
  final inwards = await tester.startGesture(map.toGlobal(from));
  for (var i = 0; i < 5; i++) {
    await inwards.moveBy(const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pump(const Duration(milliseconds: 200));
  await inwards.up();
  await map.waitForCamera(
    (camera) => camera.center.lon < atEdge.center.lon - 10 * tolerance,
  );
  await map.waitForLatestFrame();
  // The location under the pointer stayed under it.
  expect(
    map.controller.toScreenLocation(location).dx,
    closeTo(from.dx + 100, 2),
  );
}
