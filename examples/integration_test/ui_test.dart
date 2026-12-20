import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre/src/ui/map_scalebar.dart';
import 'package:material_ui/material_ui.dart';

import 'shared/test_map.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runTests();
}

void runTests() {
  group('widgets over the map', () {
    testWidgets('WidgetLayer keeps a marker on its location', (tester) async {
      const point = Geographic(lon: 2, lat: 1);
      const key = Key('marker');
      final map = await pumpMap(
        tester,
        children: [
          WidgetLayer(
            markers: [
              Marker(
                point: point,
                size: const Size.square(20),
                child: Container(key: key, color: Colors.red),
              ),
            ],
          ),
        ],
      );
      Future<void> expectOnPoint() async {
        await tester.pump(const Duration(milliseconds: 100));
        final expected = map.toGlobal(map.controller.toScreenLocation(point));
        final actual = tester.getCenter(find.byKey(key));
        expect(actual.dx, closeTo(expected.dx, 1));
        expect(actual.dy, closeTo(expected.dy, 1));
      }

      await expectOnPoint();
      await map.controller.moveCamera(
        const CameraUpdate.position(
          center: Geographic(lon: 3, lat: 2),
          zoom: 6,
        ),
      );
      await map.waitForCamera((camera) => camera.zoom > 5.9);
      await map.pumpUntil(
        () => (map.controller.camera?.zoom ?? 0) > 5.9,
        reason: () => 'the frame of the new camera never showed',
      );
      await expectOnPoint();
    });

    testWidgets('a popup in a WidgetLayer moves and closes with map taps', (
      tester,
    ) async {
      const points = [
        Geographic(lon: 0, lat: 0),
        Geographic(lon: 0.02, lat: 0),
      ];
      const key = Key('popup');
      int? selected = 0;
      var pressed = 0;
      final map = await pumpMap(
        tester,
        options: offlineOptions(zoom: 10),
        children: [
          StatefulBuilder(
            // The popup of the docs: a marker that takes pointers, closed by
            // the map's onClick, which comes before the layer's.
            builder: (context, setState) => MapPlugin(
              onClick: (_) => setState(() => selected = null),
              layers: [
                CircleLayer(
                  points: [for (final p in points) Feature(geometry: Point(p))],
                  radius: const .literal(10),
                  onClick: (event) => setState(() => selected = event.index),
                ),
              ],
              child: WidgetLayer(
                allowInteraction: true,
                markers: [
                  if (selected case final index?)
                    Marker(
                      point: points[index],
                      size: const Size(80, 52),
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: GestureDetector(
                          onTap: () => pressed++,
                          child: Container(key: key, color: Colors.white),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      );
      await map.waitForFeatures(map.center, (features) => features.isNotEmpty);
      await tester.pump();
      Offset screenOf(Geographic point) =>
          map.toGlobal(map.controller.toScreenLocation(point));
      final popup = tester.getRect(find.byKey(key));
      final location = screenOf(points[0]);
      expect(popup.bottomCenter.dx, closeTo(location.dx, 1));
      expect(popup.bottom, closeTo(location.dy - 12, 1));

      // A tap on the popup reaches its content, not the map.
      await tester.tapAt(popup.center);
      await tester.pump(const Duration(milliseconds: 400));
      expect(pressed, 1);
      expect(find.byKey(key), findsOneWidget);

      // A tap on another feature moves the popup there.
      await tester.tapAt(screenOf(points[1]));
      await map.pumpUntil(
        () => selected == 1,
        reason: () => 'the popup never moved, selected: $selected',
      );
      await tester.pump();
      expect(
        tester.getRect(find.byKey(key)).bottomCenter.dx,
        closeTo(screenOf(points[1]).dx, 1),
      );

      // A tap on the map elsewhere closes it.
      await tester.tapAt(map.toGlobal(map.center + const Offset(0, 150)));
      await map.pumpUntil(
        () => selected == null,
        reason: () => 'the popup never closed',
      );
      await tester.pump();
      expect(find.byKey(key), findsNothing);
    });

    testWidgets('WidgetLayer follows a new padding', (tester) async {
      const point = Geographic(lon: 2, lat: 1);
      const key = Key('marker');
      final children = [
        WidgetLayer(
          markers: [
            Marker(
              point: point,
              size: const Size.square(20),
              child: Container(key: key, color: Colors.red),
            ),
          ],
        ),
      ];
      final map = await pumpMap(
        tester,
        options: offlineOptions(),
        children: children,
      );
      await map.waitForLatestFrame();
      await tester.pump();
      final before = tester.getCenter(find.byKey(key));
      // The camera stays, but every screen location moves with the area.
      await map.setOptions(
        offlineOptions(padding: const EdgeInsets.only(left: 200)),
      );
      await map.pumpUntil(
        () =>
            (tester.getCenter(find.byKey(key)).dx - before.dx - 100).abs() < 1,
        reason: () =>
            'marker at ${tester.getCenter(find.byKey(key))}, was at $before',
      );
      final expected = map.toGlobal(map.controller.toScreenLocation(point));
      expect(tester.getCenter(find.byKey(key)).dy, closeTo(expected.dy, 1));
    });

    testWidgets('WidgetLayer follows the roll and the curve of a globe', (
      tester,
    ) async {
      const near = Key('near');
      const far = Key('far');
      // At zoom 0, both markers show on a flat map, also on a narrow phone
      // screen, and the far one lies more than 90° north of the center, on
      // the far side of a globe that the camera looks at from the south.
      const nearPoint = Geographic(lon: 10, lat: -10);
      final map = await pumpMap(
        tester,
        options: offlineOptions(
          center: const Geographic(lon: 0, lat: -20),
          zoom: 0,
          pitch: 30,
          roll: 20,
        ),
        children: [
          WidgetLayer(
            markers: [
              for (final (key, point) in [
                (near, nearPoint),
                (far, const Geographic(lon: 0, lat: 72)),
              ])
                Marker(
                  point: point,
                  size: const Size.square(20),
                  flat: true,
                  rotate: true,
                  child: Container(key: key, color: Colors.red),
                ),
            ],
          ),
        ],
      );
      expect(find.byKey(far), findsOneWidget);

      map.style.setProjection(const .literal(.globe));
      await map.pumpUntil(
        () => find.byKey(far).evaluate().isEmpty,
        reason: () => 'the marker on the far side never hid',
      );
      expect(find.byKey(near), findsOneWidget);
      // Closer, where the steps that the layer reads are short.
      await map.controller.moveCamera(
        const CameraUpdate.position(center: nearPoint, zoom: 2),
      );
      await map.pumpUntil(
        () => (map.controller.camera?.zoom ?? 0) == 2,
        reason: () => 'zoom 2 never showed',
      );
      await tester.pump();
      // The marker's right points east on the screen.
      final matrix = tester
          .widget<Transform>(
            find.ancestor(
              of: find.byKey(near),
              matching: find.byType(Transform),
            ),
          )
          .transform;
      final [center, east] = map.controller.toScreenLocations(const [
        nearPoint,
        Geographic(lon: 10.1, lat: -10),
      ]);
      final right = Offset(matrix.entry(0, 0), matrix.entry(1, 0));
      expect(right.direction, closeTo((east - center).direction, 0.02));
    });

    testWidgets('WidgetLayer leaves out markers outside of the map', (
      tester,
    ) async {
      final markers = ValueNotifier<List<Marker>>([]);
      addTearDown(markers.dispose);
      final map = await pumpMap(
        tester,
        options: offlineOptions(pitch: 40, roll: 10),
        children: [
          ValueListenableBuilder(
            valueListenable: markers,
            builder: (context, markers, child) => WidgetLayer(markers: markers),
          ),
        ],
      );
      await tester.pump();
      final size = tester.getSize(find.byType(MapLibreMap));
      // Markers 40 pixels wide, centered 15 and 25 pixels right of the map.
      final [partly, outside] = map.controller.toLngLats([
        Offset(size.width + 15, size.height / 2),
        Offset(size.width + 25, size.height / 2),
      ]);
      markers.value = [
        for (final (id, point) in [('partly', partly), ('outside', outside)])
          Marker(
            point: point,
            size: const Size.square(40),
            child: Container(key: Key(id), color: Colors.red),
          ),
      ];
      await tester.pump();
      expect(find.byKey(const Key('partly')), findsOneWidget);
      expect(find.byKey(const Key('outside')), findsNothing);
      expect(
        tester.getTopLeft(find.byKey(const Key('partly'))).dx -
            map.toGlobal(Offset.zero).dx,
        closeTo(size.width - 5, 1),
      );
    });

    testWidgets('MapScalebar matches the scale of the map', (tester) async {
      final map = await pumpMap(tester, children: const [MapScalebar()]);
      final scalebar = find.descendant(
        of: find.byType(MapScalebar),
        matching: find.byType(CustomPaint),
      );
      expect(scalebar, findsOneWidget);

      final widths = <double>{};
      for (final zoom in [4.0, 8.0, 12.0, 16.0]) {
        await map.controller.moveCamera(CameraUpdate.position(zoom: zoom));
        await map.pumpUntil(
          () => (map.controller.camera?.zoom ?? 0) == zoom,
          reason: () => 'zoom $zoom never showed',
        );
        await tester.pump();
        final painter =
            (scalebar.evaluate().single.widget as CustomPaint).painter!
                as ScaleBarPainter;
        final size = tester.getSize(scalebar);
        expect(size.width, closeTo(painter.width, 0.01));
        final center = tester.getCenter(scalebar) - map.toGlobal(Offset.zero);
        final lat = map.controller.toLngLat(center).lat;
        final metersPerPixel = map.controller.getMetersPerPixelAtLatitude(lat);
        // The bar takes its latitude at a corner of its area, the test at its
        // center, which differ by a little on a tall screen.
        expect(size.width, closeTo(painter.meters / metersPerPixel, 2));
        widths.add(size.width);
      }
      expect(widths, hasLength(4));
    });
  });
}
