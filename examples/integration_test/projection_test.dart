import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre/maplibre.dart';

import 'shared/test_map.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runTests();
}

/// At zoom 4 the world is 8192 logical pixels wide, so every screen corner
/// lies on the same world copy however wide the window is.
MapOptions _options() =>
    offlineOptions(center: const Geographic(lon: 1, lat: 2));

void runTests() {
  group('projection', () {
    testWidgets('the center of the camera is the center of the map', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final center = map.controller.toScreenLocation(
        const Geographic(lon: 1, lat: 2),
      );
      expect(center.dx, closeTo(map.center.dx, 0.5));
      expect(center.dy, closeTo(map.center.dy, 0.5));
      // The native map has whole logical pixels, so its center can be half a
      // pixel, 0.022 degrees at zoom 4, away from the center of the widget.
      final lngLat = map.controller.toLngLat(map.center);
      expect(lngLat.lon, closeTo(1, 0.03));
      expect(lngLat.lat, closeTo(2, 0.03));
    });

    testWidgets('the corners of the map are the visible region', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final size = map.size;
      final region = map.controller.getVisibleBounds();
      final corners = {
        Offset.zero: Geographic(lon: region.west, lat: region.north),
        Offset(size.width, 0): Geographic(lon: region.east, lat: region.north),
        Offset(0, size.height): Geographic(lon: region.west, lat: region.south),
        Offset(size.width, size.height): Geographic(
          lon: region.east,
          lat: region.south,
        ),
      };
      for (final MapEntry(key: screen, value: lngLat) in corners.entries) {
        final offset = map.controller.toScreenLocation(lngLat);
        expect(offset.dx, closeTo(screen.dx, 1), reason: '$lngLat');
        expect(offset.dy, closeTo(screen.dy, 1), reason: '$lngLat');
        final back = map.controller.toLngLat(screen);
        expect(back.lon, closeTo(lngLat.lon, 1e-4), reason: '$screen');
        expect(back.lat, closeTo(lngLat.lat, 1e-4), reason: '$screen');
      }

      final offsets = map.controller.toScreenLocations(corners.values.toList());
      final lngLats = map.controller.toLngLats(corners.keys.toList());
      for (final (i, MapEntry(key: screen, value: lngLat))
          in corners.entries.indexed) {
        expect(offsets[i].dx, closeTo(screen.dx, 1));
        expect(offsets[i].dy, closeTo(screen.dy, 1));
        expect(lngLats[i].lon, closeTo(lngLat.lon, 1e-4));
        expect(lngLats[i].lat, closeTo(lngLat.lat, 1e-4));
      }
    });

    testWidgets('screen locations round-trip on a rotated, tilted map', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 8, lat: 47),
          zoom: 6,
          bearing: 40,
          pitch: 30,
        ),
      );
      final points = [
        map.center,
        map.center + const Offset(-120, 80),
        map.center + const Offset(150, -60),
      ];
      final lngLats = map.controller.toLngLats(points);
      final back = map.controller.toScreenLocations(lngLats);
      for (var i = 0; i < points.length; i++) {
        expect(back[i].dx, closeTo(points[i].dx, 0.5));
        expect(back[i].dy, closeTo(points[i].dy, 0.5));
      }
      // Without tilt, east is turned 40 degrees counterclockwise on screen.
      await map.controller.moveCamera(const CameraUpdate.position(pitch: 0));
      await map.waitForLatestFrame();
      final east = map.controller.toScreenLocation(
        const Geographic(lon: 9, lat: 47),
      );
      final angle = atan2(east.dy - map.center.dy, east.dx - map.center.dx);
      expect(angle * 180 / pi, closeTo(-40, 2));
    });

    testWidgets('north turns against the bearing', (tester) async {
      final map = await pumpMap(tester, options: _options());
      expect(map.controller.getNorthDirection(), closeTo(0, 0.5));
      await map.controller.moveCamera(const CameraUpdate.position(bearing: 90));
      await map.waitForLatestFrame();
      // North points left on a map turned to face east.
      expect(map.controller.getNorthDirection(), closeTo(-90, 0.5));
      expect(
        map.controller.getNorthDirection(const Geographic(lon: 3, lat: 4)),
        closeTo(-90, 0.5),
      );
      await map.controller.moveCamera(
        const CameraUpdate.position(bearing: 200),
      );
      await map.waitForLatestFrame();
      expect(map.controller.getNorthDirection(), closeTo(160, 0.5));
    });

    testWidgets('getMetersPerPixelAtLatitude matches the projection', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 111.6513, lat: 35.1983),
          zoom: 14,
        ),
      );
      final y = map.size.height / 4;
      final left = map.controller.toLngLat(Offset(0, y));
      final right = map.controller.toLngLat(Offset(100, y));
      final metersPerPixel = map.controller.getMetersPerPixelAtLatitude(
        left.lat,
      );
      final meters =
          6378137 *
          (right.lon - left.lon).abs() *
          pi /
          180 *
          cos(left.lat * pi / 180);
      expect(metersPerPixel * 100, closeTo(meters, meters * 0.01));
      // The scale halves with every zoom level.
      await map.controller.moveCamera(const CameraUpdate.position(zoom: 15));
      await map.waitForLatestFrame();
      expect(
        map.controller.getMetersPerPixelAtLatitude(left.lat),
        closeTo(metersPerPixel / 2, metersPerPixel * 0.001),
      );
    });

    testWidgets('getVisibleBounds surrounds the center', (tester) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 10));
      final region = map.controller.getVisibleBounds();
      expect(region.west, inExclusiveRange(-10, 0));
      expect(region.east, inExclusiveRange(0, 10));
      expect(region.south, inExclusiveRange(-10, 0));
      expect(region.north, inExclusiveRange(0, 10));
      // A zoom level out doubles the visible longitudes.
      final width = region.east - region.west;
      await map.controller.moveCamera(const CameraUpdate.position(zoom: 9));
      await map.waitForLatestFrame();
      final wider = map.controller.getVisibleBounds();
      expect(wider.east - wider.west, closeTo(width * 2, width * 0.01));
    });

    testWidgets('visibleBoundsFor gives the bounds without moving the map', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      final before = map.controller.getCamera();
      const update = CameraUpdate.position(
        center: Geographic(lon: 20, lat: 10),
        zoom: 5,
      );
      final planned = await map.controller.visibleBoundsFor(update);
      expect(map.controller.getCamera(), before);
      await map.controller.moveCamera(update);
      await map.waitForLatestFrame();
      final shown = map.controller.getVisibleBounds();
      expect(planned.west, closeTo(shown.west, 0.05));
      expect(planned.east, closeTo(shown.east, 0.05));
      expect(planned.south, closeTo(shown.south, 0.05));
      expect(planned.north, closeTo(shown.north, 0.05));
    });

    testWidgets('visibleBoundsFor spans the antimeridian', (tester) async {
      final map = await pumpMap(tester, options: _options());
      const update = CameraUpdate.position(
        center: Geographic(lon: 180, lat: 0),
      );
      final planned = await map.controller.visibleBoundsFor(update);
      expect(planned.spansAntimeridian, isTrue);
      await map.controller.moveCamera(update);
      await map.waitForLatestFrame();
      final shown = map.controller.getVisibleBounds();
      expect(shown.spansAntimeridian, isTrue);
      expect(planned.west, closeTo(shown.west, 0.05));
      expect(planned.east, closeTo(shown.east, 0.05));
    });

    testWidgets('getVisibleRegion follows a rotated, tilted map', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 8, lat: 47),
          zoom: 6,
          bearing: 40,
          pitch: 30,
        ),
      );
      final size = map.size;
      final region = map.controller.getVisibleRegion();
      final corners = {
        Offset.zero: region.farLeft,
        Offset(size.width, 0): region.farRight,
        Offset(0, size.height): region.nearLeft,
        Offset(size.width, size.height): region.nearRight,
      };
      for (final MapEntry(key: screen, value: lngLat) in corners.entries) {
        final offset = map.controller.toScreenLocation(lngLat);
        expect(offset.dx, closeTo(screen.dx, 1), reason: '$lngLat');
        expect(offset.dy, closeTo(screen.dy, 1), reason: '$lngLat');
      }
      // The far edge of a tilted map is wider than the near one.
      expect(
        _distance(region.farLeft, region.farRight),
        greaterThan(_distance(region.nearLeft, region.nearRight)),
      );
      // The axis-aligned bounds hold every corner.
      final bounds = map.controller.getVisibleBounds();
      for (final corner in corners.values) {
        expect(corner.lon, inInclusiveRange(bounds.west - 1e-6, bounds.east));
        expect(corner.lat, inInclusiveRange(bounds.south - 1e-6, bounds.north));
      }
    });

    testWidgets('getVisibleRegion ends at the horizon', (tester) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(zoom: 6, pitch: 85, maxPitch: const .fixed(85)),
      );
      final size = map.size;
      final region = map.controller.getVisibleRegion();
      // The top corners show the sky, so the far corners sit on the left and
      // right sides of the map, at the horizon, north of the near ones.
      final [farLeft, farRight] = map.controller.toScreenLocations([
        region.farLeft,
        region.farRight,
      ]);
      expect(farLeft.dx, closeTo(0, 1));
      expect(farRight.dx, closeTo(size.width, 1));
      expect(farLeft.dy, inExclusiveRange(0, size.height));
      expect(farRight.dy, closeTo(farLeft.dy, 1));
      expect(region.farLeft.lat, greaterThan(region.nearLeft.lat));
      // Near the horizon, half a pixel spans degrees, so the bounds, which
      // also check the middle of the top edge, can reach further north.
      expect(
        map.controller.getVisibleBounds().north,
        greaterThanOrEqualTo(max(region.farLeft.lat, region.farRight.lat)),
      );
    });

    testWidgets('getVisibleRegion keeps a rolled map off the sky', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          zoom: 6,
          pitch: 85,
          roll: 90,
          maxPitch: const .fixed(85),
        ),
      );
      final size = map.size;
      final region = map.controller.getVisibleRegion();
      // The roll turns the horizon upright, so a whole side shows sky. Each
      // corner still names a coordinate that the map draws on its border.
      final corners = [
        region.farLeft,
        region.farRight,
        region.nearLeft,
        region.nearRight,
      ];
      for (final (i, screen)
          in map.controller.toScreenLocations(corners).indexed) {
        final reason = '${corners[i]} at $screen';
        expect(screen.dx, inInclusiveRange(-1, size.width + 1), reason: reason);
        expect(
          screen.dy,
          inInclusiveRange(-1, size.height + 1),
          reason: reason,
        );
        final onBorder = [
          screen.dx,
          size.width - screen.dx,
          screen.dy,
          size.height - screen.dy,
        ].any((distance) => distance.abs() < 1);
        expect(onBorder, isTrue, reason: reason);
      }
      final center = map.controller.toLngLat(map.center);
      final bounds = map.controller.getVisibleBounds();
      expect(center.lat, inInclusiveRange(bounds.south, bounds.north));
      expect(center.lon, inInclusiveRange(bounds.west, bounds.east));
    });

    testWidgets('getVisibleBounds holds the far side of a pitched globe', (
      tester,
    ) async {
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 0, lat: 30),
          zoom: 2,
          pitch: 60,
        ),
      );
      map.style.setProjection(const .literal(.globe));
      await map.pumpUntil(
        () => map.controller.isOccluded(const Geographic(lon: 180, lat: 0)),
        reason: () => 'the globe never showed',
      );
      await map.waitForLatestFrame();
      // The topmost pixel of the middle column that shows the globe.
      final x = map.size.width / 2;
      Geographic? farthest;
      for (var y = 0.0; y < map.size.height; y++) {
        final lngLat = map.controller.toLngLat(Offset(x, y));
        final back = map.controller.toScreenLocation(lngLat);
        if ((back - Offset(x, y)).distance < 1) {
          farthest = lngLat;
          break;
        }
      }
      expect(farthest, isNotNull);
      final bounds = map.controller.getVisibleBounds();
      expect(bounds.north, greaterThanOrEqualTo(farthest!.lat - 0.5));
    });

    testWidgets('the far side of the globe is occluded', (tester) async {
      final map = await pumpMap(tester, options: offlineOptions(zoom: 1));
      const front = Geographic(lon: 10, lat: 0);
      const back = Geographic(lon: 180, lat: 0);
      // A flat map hides nothing.
      expect(map.controller.isOccluded(front), isFalse);
      expect(map.controller.isOccluded(back), isFalse);

      map.style.setProjection(const .literal(.globe));
      await map.pumpUntil(
        () => map.controller.isOccluded(back),
        reason: () => 'the back of the globe never got occluded',
      );
      expect(map.controller.isOccluded(front), isFalse);
    });

    testWidgets('world points round-trip in the projection', (tester) async {
      final map = await pumpMap(tester, options: _options());
      final points = map.controller.toWorldPoints(const [
        Geographic(lon: -180, lat: 0),
        Geographic(lon: 0, lat: 0),
        Geographic(lon: 90, lat: 45),
      ]);
      expect(points[0].dx, closeTo(0, 1e-9));
      expect(points[1].dx, closeTo(0.5, 1e-9));
      expect(points[1].dy, closeTo(0.5, 1e-9));
      // Web Mercator: y = (1 - ln(tan(lat) + sec(lat)) / pi) / 2.
      const lat = 45 * pi / 180;
      expect(points[2].dx, closeTo(0.75, 1e-9));
      expect(
        points[2].dy,
        closeTo((1 - log(tan(lat) + 1 / cos(lat)) / pi) / 2, 1e-9),
      );
      final back = map.controller.toLngLatsFromWorldPoints(points.sublist(1));
      expect(back[0].lon, closeTo(0, 1e-9));
      expect(back[0].lat, closeTo(0, 1e-9));
      expect(back[1].lon, closeTo(90, 1e-9));
      expect(back[1].lat, closeTo(45, 1e-9));
    });

    testWidgets('isFullyLoaded turns true once the map is idle', (
      tester,
    ) async {
      final map = await pumpMap(tester, options: _options());
      await map.waitForEvent<MapEventIdle>();
      expect(map.controller.isFullyLoaded, isTrue);
    });

    testWidgets(
      'isFullyLoaded is false while a tile loads',
      (tester) async {
        final map = await pumpMap(tester, options: _options());
        await map.pumpUntil(
          () => map.controller.isFullyLoaded,
          reason: () => 'the map never loaded',
        );
        final release = Completer<void>();
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) async {
          await release.future;
          request.response.statusCode = HttpStatus.notFound;
          await request.response.close();
        });
        await map.style.sources.add(
          RasterSource.tiles(
            id: 'held',
            tiles: ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.png'],
          ),
        );
        await map.style.layers.add(
          RasterStyleLayer(id: 'held', sourceId: 'held'),
        );
        await map.pumpUntil(
          () => !map.controller.isFullyLoaded,
          reason: () => 'the held tiles never counted',
        );
        release.complete();
        await map.pumpUntil(
          () => map.controller.isFullyLoaded,
          reason: () => 'the map never loaded the tiles',
        );
      },
      // A browser can't serve the tiles.
      skip: kIsWeb,
    );

    testWidgets(
      'getTerrainElevation reads the height of the terrain',
      (tester) async {
        final map = await pumpMap(tester, options: offlineOptions(zoom: 10));
        expect(map.controller.getTerrainElevation(_center), isNull);

        // Every pixel of the tiles is 1000 m high, exaggerated twice.
        await _addTerrain(tester, map, exaggeration: 2);
        expect(map.controller.getTerrainElevation(_center), closeTo(2000, 1));

        map.style.setTerrain(null);
        await map.pumpUntil(
          () => map.controller.getTerrainElevation(_center) == null,
          reason: () => 'the terrain never went away',
        );
      },
      // A browser can't serve the tiles.
      skip: kIsWeb,
    );

    testWidgets(
      'the center stands on the terrain unless centerClampedToGround is false',
      (tester) async {
        final map = await pumpMap(tester, options: offlineOptions(zoom: 10));
        await _addTerrain(tester, map);
        const update = CameraUpdate.position(centerAltitude: 5000);
        await map.controller.moveCamera(update);
        expect(map.controller.getCamera().centerAltitude, closeTo(1000, 1));

        await map.setOptions(
          offlineOptions(zoom: 10, centerClampedToGround: false),
        );
        await map.controller.moveCamera(update);
        expect(map.controller.getCamera().centerAltitude, closeTo(5000, 1e-6));
      },
      // A browser can't serve the tiles.
      skip: kIsWeb,
    );
  });
}

/// Adds a 3D terrain whose every pixel is 1000 m high, and waits until the
/// map shows it.
Future<void> _addTerrain(
  WidgetTester tester,
  TestMap map, {
  double exaggeration = 1,
}) async {
  final tile = await tester.runAsync(() => _demTile(_terrarium1000m));
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) {
    request.response
      ..headers.contentType = ContentType('image', 'png')
      ..add(tile!);
    unawaited(request.response.close());
  });
  await map.style.sources.add(
    RasterDemSource.tiles(
      id: 'dem',
      tiles: ['http://127.0.0.1:${server.port}/{z}/{x}/{y}.png'],
      encoding: const RasterDemTerrariumEncoding(),
    ),
  );
  map.style.setTerrain(
    StyleTerrain(sourceId: 'dem', exaggeration: exaggeration),
  );
  // Flat until the tiles loaded.
  await map.pumpUntil(
    () => (map.controller.getTerrainElevation(_center) ?? 0) > 0,
    reason: () =>
        'the terrain never showed, last: '
        '${map.controller.getTerrainElevation(_center)}',
  );
}

const _center = Geographic(lon: 0, lat: 0);

/// 1000 m in the Terrarium encoding: `r * 256 + g + b / 256 - 32768`.
const _terrarium1000m = ui.Color.fromARGB(255, 131, 232, 0);

/// A PNG elevation tile of 256 pixels whose every pixel is [color].
Future<Uint8List> _demTile(ui.Color color) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawColor(color, ui.BlendMode.src);
  final image = await recorder.endRecording().toImage(256, 256);
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return png!.buffer.asUint8List();
}

/// The angle in degrees between [a] and [b] seen from the center of the
/// earth.
double _distance(Geographic a, Geographic b) {
  double rad(double deg) => deg * pi / 180;
  final c =
      sin(rad(a.lat)) * sin(rad(b.lat)) +
      cos(rad(a.lat)) * cos(rad(b.lat)) * cos(rad(b.lon - a.lon));
  return acos(c.clamp(-1, 1)) * 180 / pi;
}
