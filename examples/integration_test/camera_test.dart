import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre/maplibre.dart';

import 'shared/test_map.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runTests();
}

void runTests() {
  group('camera', () {
    testWidgets('moveCamera jumps to the new camera', (tester) async {
      final map = await pumpMap(tester);
      await map.controller.moveCamera(
        const CameraUpdate.position(
          center: Geographic(lon: 1, lat: 2),
          zoom: 5,
          bearing: 10,
          pitch: 20,
        ),
      );
      final camera = map.controller.getCamera();
      expect(camera.center.lon, closeTo(1, 1e-6));
      expect(camera.center.lat, closeTo(2, 1e-6));
      expect(camera.zoom, closeTo(5, 1e-6));
      expect(camera.bearing, closeTo(10, 1e-6));
      expect(camera.pitch, closeTo(20, 1e-6));
    });

    testWidgets('moveCamera keeps the values it is not given', (tester) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 5, lat: 6),
          zoom: 3,
          bearing: 15,
        ),
      );
      await map.controller.moveCamera(const CameraUpdate.position(zoom: 7));
      final camera = map.controller.getCamera();
      expect(camera.zoom, closeTo(7, 1e-6));
      expect(camera.center.lon, closeTo(5, 1e-6));
      expect(camera.center.lat, closeTo(6, 1e-6));
      expect(camera.bearing, closeTo(15, 1e-6));
    });

    testWidgets('moveCamera reports the camera events', (tester) async {
      final map = await pumpMap(tester);
      final since = map.events.length;
      await map.controller.moveCamera(const CameraUpdate.position(zoom: 6));
      final moved = await map.waitForEvent<MapEventCameraMove>(since: since);
      expect(moved.camera.zoom, closeTo(6, 1e-6));
      expect(moved.reason, CameraChangeReason.programmatic);
      final end = await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(end.camera.zoom, closeTo(6, 1e-6));
      expect(end.reason, CameraChangeReason.programmatic);
      final start = map.events
          .skip(since)
          .whereType<MapEventCameraMoveStart>()
          .first;
      expect(start.reason, CameraChangeReason.programmatic);
    });

    testWidgets('the camera widgets see follows the frame on screen', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      await map.controller.moveCamera(
        const CameraUpdate.position(center: Geographic(lon: 20, lat: 10)),
      );
      final camera = await map.waitForCamera(
        (_) => (map.controller.camera?.center.lon ?? 0) > 19.99,
      );
      expect(map.controller.camera!.center.lon, closeTo(20, 1e-6));
      expect(camera.center.lat, closeTo(10, 1e-6));
    });

    testWidgets('animateCamera completes at the new camera', (tester) async {
      final map = await pumpMap(tester);
      final since = map.events.length;
      final result = await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.position(
            center: Geographic(lon: 30, lat: 20),
            zoom: 6,
            bearing: 45,
            pitch: 30,
          ),
          // Long enough that a slow CI runner reads the camera mid-way.
          animation: const CameraAnimation.fly(duration: Duration(seconds: 1)),
        ),
        reason: 'animateCamera',
      );
      expect(result, CameraAnimationResult.completed);
      final camera = map.controller.getCamera();
      expect(camera.center.lon, closeTo(30, 1e-4));
      expect(camera.center.lat, closeTo(20, 1e-4));
      expect(camera.zoom, closeTo(6, 1e-4));
      expect(camera.bearing, closeTo(45, 1e-4));
      expect(camera.pitch, closeTo(30, 1e-4));
      // An animation passes through cameras between the two ends, unless the
      // browser prefers reduced motion, as headless Chrome does.
      if (kIsWeb) return;
      final zooms = map.events
          .skip(since)
          .whereType<MapEventCameraMove>()
          .map((event) => event.camera.zoom)
          .where((zoom) => zoom > 4.01 && zoom < 5.99);
      expect(zooms, isNotEmpty);
    });

    testWidgets('animateCamera eases to the new camera', (tester) async {
      final map = await pumpMap(tester);
      final result = await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.position(zoom: 6, bearing: 30, roll: 10),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 200),
            curve: Curves.easeOut,
          ),
        ),
        reason: 'animateCamera',
      );
      expect(result, CameraAnimationResult.completed);
      final camera = map.controller.getCamera();
      expect(camera.zoom, closeTo(6, 1e-4));
      expect(camera.bearing, closeTo(30, 1e-4));
      expect(camera.roll, closeTo(10, 1e-4));
    });

    testWidgets('a flight longer than its maxDuration jumps', (tester) async {
      final map = await pumpMap(tester);
      final since = map.events.length;
      final result = await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.position(
            center: Geographic(lon: 150, lat: 20),
            zoom: 6,
          ),
          animation: const CameraAnimation.fly(
            duration: Duration(seconds: 5),
            maxDuration: Duration(milliseconds: 100),
          ),
        ),
        reason: 'animateCamera',
      );
      expect(result, CameraAnimationResult.completed);
      // No camera on the way, where a flight zooms out.
      final moves = map.events.skip(since).whereType<MapEventCameraMove>();
      expect(moves, isNotEmpty);
      for (final move in moves) {
        expect(move.camera.zoom, closeTo(6, 1e-4));
      }
    });

    testWidgets('limits that get tighter jump without a bounds animation', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      await map.setOptions(offlineOptions(minZoom: 6));
      await map.waitForCamera((camera) => (camera.zoom - 6).abs() < 1e-4);
      final zooms = map.events
          .whereType<MapEventCameraMove>()
          .map((event) => event.camera.zoom)
          .where((zoom) => zoom > 4.01 && zoom < 5.99);
      expect(zooms, isEmpty);
    });

    testWidgets('a bounds animation eases into limits that get tighter', (
      tester,
    ) async {
      // The animation is set from the start, as an app sets it, and only
      // the limits change.
      const animation = CameraAnimationEase(duration: Duration(seconds: 1));
      final map = await pumpMap(
        tester,
        options: offlineOptions(boundsAnimation: animation),
      );
      final since = map.events.length;
      await map.setOptions(
        offlineOptions(minZoom: 6, boundsAnimation: animation),
      );
      await map.waitForCamera((camera) => (camera.zoom - 6).abs() < 1e-4);
      final zooms = map.events
          .skip(since)
          .whereType<MapEventCameraMove>()
          .map((event) => event.camera.zoom)
          .where((zoom) => zoom > 4.01 && zoom < 5.99);
      expect(zooms, isNotEmpty);
    }, skip: kIsWeb); // Headless Chrome prefers reduced motion.

    testWidgets('fitting bounds shows the bounds', (tester) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 1));
      const bounds = GeoBox(west: 10, east: 20, south: 40, north: 50);
      await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.bounds(bounds),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 100),
          ),
        ),
        reason: 'fit bounds',
      );
      await map.waitForLatestFrame();
      final region = map.controller.getVisibleBounds();
      expect(region.west, lessThanOrEqualTo(10 + 1e-3));
      expect(region.east, greaterThanOrEqualTo(20 - 1e-3));
      expect(region.south, lessThanOrEqualTo(40 + 1e-3));
      expect(region.north, greaterThanOrEqualTo(50 - 1e-3));
      // The bounds fill the map in at least one direction.
      final west = map.controller.toScreenLocation(
        const Geographic(lon: 10, lat: 45),
      );
      final north = map.controller.toScreenLocation(
        const Geographic(lon: 15, lat: 50),
      );
      expect(
        west.dx < 2 || north.dy < 2,
        isTrue,
        reason: 'west edge at $west, north edge at $north',
      );
    });

    testWidgets('a north orientation turns the map and keeps the bearing', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: offlineOptions());
      Offset north() =>
          map.controller.toScreenLocation(const Geographic(lon: 0, lat: 10));
      await map.waitForLatestFrame();
      expect(north().dy, lessThan(map.center.dy));

      await map.setOptions(
        offlineOptions(northOrientation: NorthOrientation.right),
      );
      await map.pumpUntil(
        () => north().dx > map.center.dx + 10,
        reason: () => 'north at ${north()}, map center at ${map.center}',
      );
      expect(north().dy, closeTo(map.center.dy, 1));
      expect(map.controller.getCamera().bearing, 0);
    });

    testWidgets('padding and focus move the center of the camera', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(padding: const EdgeInsets.only(top: 200)),
      );
      // The padding is not part of CameraPosition, so waitForLatestFrame
      // can't tell a frame with it from the earlier frame at the same center.
      Offset center() =>
          map.controller.toScreenLocation(const Geographic(lon: 0, lat: 0));
      await map.pumpUntil(
        () => (center().dy - map.center.dy - 100).abs() < 1,
        reason: () => 'center at ${center()}, map center at ${map.center}',
      );
      expect(center().dx, closeTo(map.center.dx, 1));

      // Halfway between the middle and the bottom edge of the visible area.
      await map.controller.moveCamera(
        const CameraUpdate.position(focus: Alignment(0, 0.5)),
      );
      await map.waitForLatestFrame();
      final visibleHeight = map.size.height - 200;
      expect(map.controller.camera!.focus, const Alignment(0, 0.5));
      expect(center().dy, closeTo(200 + visibleHeight * 0.75, 1));
      expect(center().dx, closeTo(map.center.dx, 1));
    });

    for (final initCamera in [true, false]) {
      testWidgets('a new padding moves the center at once '
          '(${initCamera ? 'with' : 'without'} an initial camera)', (
        tester,
      ) async {
        // Without an initial camera, the map takes the style's camera and
        // applies its camera limits only once the style loaded.
        final options = initCamera
            ? offlineOptions()
            : MapOptions(style: MapStyle.json(offlineStyle));
        final map = await pumpMap(tester, options: options);
        await map.waitForLatestFrame();
        final lngLat = map.controller.getCamera().center;
        Offset center() => map.controller.toScreenLocation(lngLat);
        expect(center().dx, closeTo(map.center.dx, 1));

        await map.setOptions(
          initCamera
              ? offlineOptions(padding: const EdgeInsets.only(left: 200))
              : MapOptions(
                  style: MapStyle.json(offlineStyle),
                  padding: const EdgeInsets.only(left: 200),
                ),
        );
        // The center stays and draws in the middle of the new area.
        await map.pumpUntil(
          () => (center().dx - map.center.dx - 100).abs() < 1,
          reason: () => 'center at ${center()}, map center at ${map.center}',
        );
        expect(center().dy, closeTo(map.center.dy, 1));
        expect(
          map.controller.getCamera().center.lon,
          closeTo(lngLat.lon, 1e-6),
        );
      });
    }

    testWidgets('a new padding with PaddingKeep.picture keeps the picture', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: offlineOptions());
      await map.waitForLatestFrame();
      final lngLat = map.controller.getCamera().center;
      await map.setOptions(
        offlineOptions(
          padding: const EdgeInsets.only(left: 200),
          paddingKeep: PaddingKeep.picture,
        ),
      );
      // The location under the new focus becomes the center, and the old
      // center stays where it was on the screen.
      await map.pumpUntil(
        () => map.controller.getCamera().center.lon != lngLat.lon,
        reason: () => 'center at ${map.controller.getCamera().center}',
      );
      await map.waitForLatestFrame();
      final old = map.controller.toScreenLocation(lngLat);
      expect(old.dx, closeTo(map.center.dx, 1));
      expect(old.dy, closeTo(map.center.dy, 1));
      final center = map.controller.toScreenLocation(
        map.controller.getCamera().center,
      );
      expect(center.dx, closeTo(map.center.dx + 100, 1));
    });

    testWidgets('fitting bounds around a center keeps the center', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: offlineOptions());
      const bounds = GeoBox(west: 0, south: 0, east: 10, north: 10);
      const center = Geographic(lon: 1, lat: 1);
      await map.controller.moveCamera(
        const CameraUpdate.bounds(bounds, center: center),
      );
      await map.waitForLatestFrame();
      final camera = map.controller.getCamera();
      expect(camera.center.lon, closeTo(center.lon, 1e-6));
      expect(camera.center.lat, closeTo(center.lat, 1e-6));
      final northEast = map.controller.toScreenLocation(
        Geographic(lon: bounds.east, lat: bounds.north),
      );
      expect(northEast.dx, lessThanOrEqualTo(map.size.width + 1));
      expect(northEast.dy, greaterThanOrEqualTo(-1));
    });

    testWidgets('a non-finite oblique offset keeps the projection', (
      tester,
    ) async {
      final messages = <MapLogMessage>[];
      MapLibreLog.onMessage = messages.add;
      addTearDown(() => MapLibreLog.onMessage = null);
      // mln-rs rejects a whole options call with a non-finite offset, so
      // the padding of the same call shows that the call went through.
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          padding: const EdgeInsets.only(left: 200),
          cameraProjection: const CameraProjection.oblique(
            heightOffset: Offset(double.nan, 0),
          ),
        ),
      );
      await map.waitForLatestFrame();
      final center = map.controller.toScreenLocation(
        map.controller.getCamera().center,
      );
      expect(center.dx, closeTo(map.center.dx + 100, 1));
      expect(
        messages.map((message) => message.message),
        contains(contains("isn't finite")),
      );
    });

    testWidgets('fitting bounds fits them inside the padding', (tester) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(padding: const EdgeInsets.only(top: 200)),
      );
      const bounds = GeoBox(west: -10, south: -10, east: 10, north: 10);
      await map.controller.moveCamera(const CameraUpdate.bounds(bounds));
      await map.waitForLatestFrame();
      final northWest = map.controller.toScreenLocation(
        Geographic(lon: bounds.west, lat: bounds.north),
      );
      final southEast = map.controller.toScreenLocation(
        Geographic(lon: bounds.east, lat: bounds.south),
      );
      expect(northWest.dy, greaterThanOrEqualTo(200 - 1));
      expect(northWest.dx, greaterThanOrEqualTo(-1));
      expect(southEast.dy, lessThanOrEqualTo(map.size.height + 1));
      expect(southEast.dx, lessThanOrEqualTo(map.size.width + 1));
      // The bounds are centered in the area inside the padding.
      expect(
        (northWest.dy + southEast.dy) / 2,
        closeTo(200 + (map.size.height - 200) / 2, 1),
      );
    });

    testWidgets('fitting points shows every point', (tester) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 1));
      await map.controller.moveCamera(
        const CameraUpdate.points([
          Geographic(lon: -30, lat: 10),
          Geographic(lon: 0, lat: -20),
          Geographic(lon: 30, lat: 25),
        ]),
      );
      await map.waitForLatestFrame();
      final bounds = map.controller.getVisibleBounds();
      expect(bounds.west, lessThanOrEqualTo(-30 + 1e-3));
      expect(bounds.east, greaterThanOrEqualTo(30 - 1e-3));
      expect(bounds.south, lessThanOrEqualTo(-20 + 1e-3));
      expect(bounds.north, greaterThanOrEqualTo(25 - 1e-3));
    });

    testWidgets('fitting a geometry respects maxZoom', (tester) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 1));
      await map.controller.moveCamera(
        CameraUpdate.geometry(
          LineString.from(const [
            Geographic(lon: 8, lat: 47),
            Geographic(lon: 8.001, lat: 47.001),
          ]),
          maxZoom: 10,
        ),
      );
      final camera = map.controller.getCamera();
      expect(camera.zoom, closeTo(10, 1e-6));
      expect(camera.center.lon, closeTo(8.0005, 1e-3));
      expect(camera.center.lat, closeTo(47.0005, 1e-3));
    });

    testWidgets('cameraFor computes a camera without moving the map', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 1));
      final before = map.controller.getCamera();
      final camera = await map.controller.cameraFor(
        const CameraUpdate.bounds(
          GeoBox(west: 10, east: 20, south: 40, north: 50),
        ),
      );
      expect(camera.zoom, greaterThan(before.zoom + 1));
      expect(camera.center.lon, closeTo(15, 0.5));
      expect(map.controller.getCamera(), before);
      await map.controller.moveCamera(camera.toCameraUpdate());
      final moved = map.controller.getCamera();
      expect(moved.zoom, closeTo(camera.zoom, 1e-6));
      expect(moved.center.lon, closeTo(camera.center.lon, 1e-6));
      expect(moved.center.lat, closeTo(camera.center.lat, 1e-6));
    });

    testWidgets('the field of view and center altitude move with the camera', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      expect(
        map.controller.getCamera().fieldOfView,
        closeTo(CameraPosition.defaultFieldOfView, 1e-6),
      );
      const update = CameraUpdate.position(
        fieldOfView: 50,
        centerAltitude: 800,
      );
      final planned = await map.controller.cameraFor(update);
      expect(planned.fieldOfView, closeTo(50, 1e-6));
      expect(planned.centerAltitude, closeTo(800, 1e-6));
      await map.controller.moveCamera(update);
      final camera = map.controller.getCamera();
      expect(camera.fieldOfView, closeTo(50, 1e-6));
      expect(camera.centerAltitude, closeTo(800, 1e-6));
      await map.controller.moveCamera(const CameraUpdate.position(zoom: 3));
      expect(map.controller.getCamera().fieldOfView, closeTo(50, 1e-6));
    });

    testWidgets('lookAt looks at the target from its position', (tester) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(maxPitch: const .fixed(85)),
      );
      const target = Geographic(lon: 11, lat: 47, elev: 500);
      final result = await map.pumpFuture(
        map.controller.animateCamera(
          // About 11 km south of the target and 5 km above it.
          const CameraUpdate.lookAt(
            target,
            from: Geographic(lon: 11, lat: 46.9, elev: 5500),
          ),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 200),
          ),
        ),
        reason: 'animateCamera',
      );
      expect(result, CameraAnimationResult.completed);
      final camera = map.controller.getCamera();
      expect(camera.center.lon, closeTo(11, 1e-6));
      expect(camera.center.lat, closeTo(47, 1e-6));
      expect(camera.centerAltitude, closeTo(500, 1e-6));
      expect(camera.bearing, closeTo(0, 1e-6));
      // atan(11.1 km / 5 km), as the Mercator scale at 47 degrees applies to
      // both distances.
      expect(camera.pitch, closeTo(65.75, 0.2));
    });

    testWidgets('isCameraMoving follows the camera move events', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      expect(map.controller.isCameraMoving, isFalse);
      final since = map.events.length;
      final animation = map.controller.animateCamera(
        const CameraUpdate.position(zoom: 6),
        animation: const CameraAnimation.ease(duration: Duration(seconds: 1)),
      );
      await map.waitForEvent<MapEventCameraMoveStart>(since: since);
      expect(map.controller.isCameraMoving, isTrue);
      await map.pumpFuture(animation, reason: 'animateCamera');
      await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(map.controller.isCameraMoving, isFalse);
    });

    testWidgets('fitting bounds with a focus replaces the previous focus', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      await map.controller.moveCamera(
        const CameraUpdate.position(zoom: 4, focus: Alignment(0, -0.5)),
      );
      await map.pumpFuture(
        map.controller.animateCamera(
          const CameraUpdate.bounds(
            GeoBox(west: -10, east: 10, south: -10, north: 10),
            focus: Alignment.center,
          ),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 100),
          ),
        ),
        reason: 'fit bounds',
      );
      await map.waitForLatestFrame();
      final center = map.controller.toScreenLocation(
        const Geographic(lon: 0, lat: 0),
      );
      expect(center.dx, closeTo(map.center.dx, 1));
      expect(center.dy, closeTo(map.center.dy, 1));
    });

    testWidgets('stopCamera cancels a running animation', (tester) async {
      final map = await pumpMap(tester);
      final animation = map.controller.animateCamera(
        const CameraUpdate.position(zoom: 8),
        animation: const CameraAnimation.ease(duration: Duration(seconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await map.controller.stopCamera();
      final result = await map.pumpFuture(animation, reason: 'animation');
      final zoom = map.controller.getCamera().zoom;
      // On web, the animation already jumped to its end if the browser
      // prefers reduced motion, as headless Chrome does.
      if (kIsWeb && result == CameraAnimationResult.completed) {
        expect(zoom, closeTo(8, 1e-6));
      } else {
        expect(result, CameraAnimationResult.cancelled);
        expect(zoom, lessThan(7));
      }
    });

    testWidgets('a new camera move cancels a running animation', (
      tester,
    ) async {
      final map = await pumpMap(tester);
      final animation = map.controller.animateCamera(
        const CameraUpdate.position(
          center: Geographic(lon: 80, lat: 30),
          zoom: 6,
        ),
        animation: const CameraAnimation.fly(duration: Duration(seconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 300));
      // On web, the animation already jumped to its end if the browser
      // prefers reduced motion, as headless Chrome does.
      final before = map.controller.getCamera();
      final finished =
          kIsWeb &&
          (before.zoom - 6).abs() < 1e-6 &&
          (before.center.lon - 80).abs() < 1e-6;
      await map.controller.moveCamera(
        const CameraUpdate.position(
          center: Geographic(lon: -20, lat: -10),
          zoom: 3,
        ),
      );
      final result = await map.pumpFuture(animation, reason: 'animation');
      expect(
        result,
        finished
            ? CameraAnimationResult.completed
            : CameraAnimationResult.cancelled,
      );
      final camera = map.controller.getCamera();
      expect(camera.zoom, closeTo(3, 1e-6));
      expect(camera.center.lon, closeTo(-20, 1e-6));
    });
  });

  group('MapLibreMap.camera', () {
    CameraPosition at(double lon, {double zoom = 5}) => CameraPosition(
      center: Geographic(lon: lon, lat: 10),
      zoom: zoom,
      bearing: 20,
      pitch: 0,
    );

    bool near(CameraPosition a, CameraPosition b) =>
        (a.center.lon - b.center.lon).abs() < 1e-6 &&
        (a.center.lat - b.center.lat).abs() < 1e-6 &&
        (a.zoom - b.zoom).abs() < 1e-6 &&
        (a.bearing - b.bearing).abs() < 1e-6;

    testWidgets('the map starts at the camera', (tester) async {
      final map = await pumpMap(tester, camera: at(30));
      expect(near(map.controller.getCamera(), at(30)), isTrue);
      expect(near(map.controller.camera!, at(30)), isTrue);
    });

    testWidgets('a new camera reaches the frame on screen', (tester) async {
      final seen = <CameraPosition>[];
      final map = await pumpMap(
        tester,
        camera: at(0),
        children: [
          Builder(
            builder: (context) {
              // On web, the children build before the map has a camera.
              if (CameraPosition.maybeOf(context) case final camera?) {
                seen.add(camera);
              }
              return const SizedBox.shrink();
            },
          ),
        ],
      );
      final since = map.events.length;
      await map.setCamera(at(40, zoom: 6));
      await map.waitForFrame((shown) => near(shown, at(40, zoom: 6)));
      expect(near(map.controller.getCamera(), at(40, zoom: 6)), isTrue);
      expect(near(seen.last, at(40, zoom: 6)), isTrue);
      final moved = await map.waitForEvent<MapEventCameraMove>(since: since);
      expect(moved.reason, CameraChangeReason.programmatic);
    });

    testWidgets('the map follows a camera that changes in every frame', (
      tester,
    ) async {
      final map = await pumpMap(tester, camera: at(0));
      for (var i = 1; i <= 30; i++) {
        await map.setCamera(at(i.toDouble()));
        await tester.pump(const Duration(milliseconds: 16));
        // The map image never runs ahead of the camera the app set.
        expect(map.controller.camera!.center.lon, lessThanOrEqualTo(i + 1e-6));
      }
      await map.waitForFrame((shown) => near(shown, at(30)));
    });

    testWidgets('gestures do not move the camera while it is set', (
      tester,
    ) async {
      final map = await pumpMap(tester, camera: at(10));
      final gesture = await tester.startGesture(map.toGlobal(map.center));
      for (var i = 0; i < 10; i++) {
        await gesture.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(near(map.controller.getCamera(), at(10)), isTrue);
    });

    testWidgets('without the camera, the controller moves the map again', (
      tester,
    ) async {
      final map = await pumpMap(tester, camera: at(10));
      await map.setCamera(null);
      await map.controller.moveCamera(
        const CameraUpdate.position(center: Geographic(lon: -30, lat: 0)),
      );
      await map.waitForCamera((camera) => camera.center.lon < -29.99);
      await map.setCamera(at(15));
      await map.waitForFrame((shown) => near(shown, at(15)));
    });

    testWidgets('map callbacks may rebuild the app while the camera moves', (
      tester,
    ) async {
      var lon = 0.0;
      var idles = 0;
      var frames = 0;
      late StateSetter rebuild;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return MapLibreMap.withCamera(
                camera: at(lon),
                options: offlineOptions(),
                onIdle: (_) => rebuild(() => idles++),
                onRenderFrame: (_) => rebuild(() => frames++),
              );
            },
          ),
        ),
      );
      final deadline = DateTime.now().add(defaultTimeout);
      while (idles == 0) {
        if (DateTime.now().isAfter(deadline)) fail('The map never got idle');
        await tester.pump(const Duration(milliseconds: 50));
      }
      final idlesBefore = idles;
      for (var i = 1; i <= 10; i++) {
        rebuild(() => lon = i.toDouble());
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
      }
      final idleDeadline = DateTime.now().add(defaultTimeout);
      while (idles == idlesBefore) {
        if (DateTime.now().isAfter(idleDeadline)) {
          fail('The map never got idle after the moves');
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(tester.takeException(), isNull);
      expect(frames, greaterThan(0));
    });
  });
}
