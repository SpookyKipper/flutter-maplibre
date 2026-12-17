import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

import 'shared/mocks.dart';
import 'shared/ui_app.dart';

/// A camera over a flat map around (0, 0): degrees as pixels, turned by
/// [bearing], squashed by [pitch] and then turned by [roll] on the screen,
/// all in degrees. [mirrored] draws the ground as the far side of a globe.
/// [scale] gives the pixels of a degree.
Offset Function(Geographic) _projection({
  double bearing = 0,
  double pitch = 0,
  double roll = 0,
  bool mirrored = false,
  double scale = 1,
}) => (point) {
  var x = point.lon * scale * (mirrored ? -1 : 1);
  var y = -point.lat * scale;
  final b = -bearing * pi / 180;
  (x, y) = (x * cos(b) - y * sin(b), x * sin(b) + y * cos(b));
  y *= cos(pitch * pi / 180);
  final r = roll * pi / 180;
  (x, y) = (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r));
  return Offset(200 + x, 300 + y);
};

void main() {
  setUpAll(() => registerFallbackValue(<Geographic>[]));

  /// Pumps a [WidgetLayer] with [markers] over a map that projects with
  /// [projection].
  Future<void> pumpLayer(
    WidgetTester tester,
    List<Marker> markers, {
    Offset Function(Geographic)? projection,
    WidgetLayerCluster? cluster,
    double zoom = 0,
    MockMapController? mapController,
  }) async {
    final camera = CameraPosition(
      center: const Geographic(lon: 0, lat: 0),
      zoom: zoom,
      bearing: 0,
      pitch: 0,
    );
    final controller = mapController ?? MockMapController();
    when(controller.getCamera).thenReturn(camera);
    when(() => controller.toScreenLocations(any())).thenAnswer(
      (invocation) =>
          (invocation.positionalArguments.single as List<Geographic>)
              .map(projection ?? _projection())
              .toList(),
    );
    await tester.pumpWidget(
      App(
        camera: camera,
        controller: controller,
        children: [WidgetLayer(markers: markers, cluster: cluster)],
      ),
    );
  }

  Marker marker({bool flat = false, bool rotate = false}) => Marker(
    point: const Geographic(lon: 0, lat: 0),
    size: const Size.square(50),
    alignment: Alignment.bottomCenter,
    flat: flat,
    rotate: rotate,
    child: const SizedBox.square(dimension: 50),
  );

  /// The transform of the only marker, in the screen's plane: where the
  /// marker's right and down point.
  (Offset, Offset) transform(WidgetTester tester) {
    final matrix = tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(WidgetLayer),
            matching: find.byType(Transform),
          ),
        )
        .transform;
    return (
      Offset(matrix.entry(0, 0), matrix.entry(1, 0)),
      Offset(matrix.entry(0, 1), matrix.entry(1, 1)),
    );
  }

  final markerBoxes = find.descendant(
    of: find.byType(WidgetLayer),
    matching: find.byType(Positioned),
  );

  Matcher offsetCloseTo(Offset expected) => isA<Offset>()
      .having((o) => o.dx, 'dx', closeTo(expected.dx, 1e-6))
      .having((o) => o.dy, 'dy', closeTo(expected.dy, 1e-6));

  group('WidgetLayer', () {
    testWidgets('places markers at their locations', (tester) async {
      const size = 50.0;
      final markers = [
        for (final lon in [1.0, 2.0, 3.0])
          Marker(
            point: Geographic(lon: lon, lat: 1),
            size: const Size.square(size),
            alignment: Alignment.topLeft,
            child: const Icon(Icons.circle, size: size),
          ),
      ];
      await pumpLayer(tester, markers);

      final positioned = tester
          .widgetList<Positioned>(
            find.descendant(
              of: find.byType(WidgetLayer),
              matching: find.byType(Positioned),
            ),
          )
          .toList();
      expect(positioned, hasLength(3));
      for (final (i, p) in positioned.indexed) {
        expect(p.left, closeTo(201.0 + i, 1e-6));
        expect(p.top, closeTo(299, 1e-6));
        expect(p.width, size);
        expect(p.height, size);
      }
      expect(tester.getSize(find.byType(Icon).first), const Size.square(50));
    });

    testWidgets('keeps an upright marker upright', (tester) async {
      await pumpLayer(tester, [
        marker(),
      ], projection: _projection(bearing: 40, pitch: 50, roll: 20));
      final (right, down) = transform(tester);
      expect(right, offsetCloseTo(const Offset(1, 0)));
      expect(down, offsetCloseTo(const Offset(0, 1)));
    });

    testWidgets('turns a rotating marker towards north', (tester) async {
      await pumpLayer(tester, [
        marker(rotate: true),
      ], projection: _projection(bearing: 90));
      final (right, down) = transform(tester);
      expect(right, offsetCloseTo(const Offset(0, -1)));
      expect(down, offsetCloseTo(const Offset(1, 0)));
    });

    testWidgets('turns a rotating marker with the roll', (tester) async {
      await pumpLayer(tester, [
        marker(rotate: true),
      ], projection: _projection(roll: 30));
      final (right, down) = transform(tester);
      expect(right, offsetCloseTo(Offset(cos(pi / 6), sin(pi / 6))));
      expect(down, offsetCloseTo(Offset(-sin(pi / 6), cos(pi / 6))));
    });

    testWidgets('lays a flat marker on the tilted ground', (tester) async {
      await pumpLayer(tester, [
        marker(flat: true, rotate: true),
      ], projection: _projection(bearing: 30, pitch: 60));
      // As the map draws its ground: turned by the bearing, then squashed.
      final expected = Matrix4.identity()
        ..rotateX(60 * pi / 180)
        ..rotateZ(-30 * pi / 180);
      final (right, down) = transform(tester);
      expect(
        right,
        offsetCloseTo(Offset(expected.entry(0, 0), expected.entry(1, 0))),
      );
      expect(
        down,
        offsetCloseTo(Offset(expected.entry(0, 1), expected.entry(1, 1))),
      );
    });

    testWidgets('keeps the top of a flat marker towards the top of the '
        'screen', (tester) async {
      await pumpLayer(tester, [
        marker(flat: true),
      ], projection: _projection(bearing: 30, pitch: 60, roll: 20));
      final (right, down) = transform(tester);
      // Its top shows straight up, foreshortened by the pitch, and its right
      // keeps its length along the ground.
      expect(down.dx, closeTo(0, 1e-6));
      expect(down.dy, greaterThan(0));
      expect(down.dy, lessThan(1));
      expect(right.distance, lessThanOrEqualTo(1 + 1e-6));
      expect(right.dx, greaterThan(0));
    });

    testWidgets('shows a marker at a pole', (tester) async {
      await pumpLayer(tester, [
        const Marker(
          point: Geographic(lon: 0, lat: 90),
          size: Size.square(50),
          flat: true,
          child: SizedBox.square(dimension: 50),
        ),
      ]);
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets('hides a marker on the far side of a globe', (tester) async {
      await pumpLayer(tester, [
        marker(),
        marker(flat: true, rotate: true),
      ], projection: _projection(mirrored: true));
      expect(markerBoxes, findsNothing);
    });

    testWidgets('leaves out markers outside of the map', (tester) async {
      // The map is 800 by 600 pixels, with (0, 0) at (200, 300) and 10
      // pixels per degree. Each marker is 50 pixels wide and high, below
      // its location.
      Marker at(double lon, double lat, int id) => Marker(
        point: Geographic(lon: lon, lat: lat),
        size: const Size.square(50),
        alignment: Alignment.topCenter,
        child: SizedBox.square(key: ValueKey('marker $id'), dimension: 50),
      );
      await pumpLayer(tester, [
        // Partly on the map, at each of its edges.
        at(-22, 0, 1), // x -245 to -195
        at(62, 0, 2), // x 595 to 645
        at(0, 34, 3), // y -40 to 10
        at(0, -29, 4), // y 590 to 640
        // Just outside of each edge.
        at(-23, 0, 5), // x -255 to -205
        at(63, 0, 6), // x 605 to 655
        at(0, 36, 7), // y -60 to -10
        at(0, -30.5, 8), // y 605 to 655
      ], projection: _projection(scale: 10));
      for (final id in [1, 2, 3, 4]) {
        expect(
          find.byKey(ValueKey('marker $id')),
          findsOneWidget,
          reason: '$id',
        );
      }
      for (final id in [5, 6, 7, 8]) {
        expect(find.byKey(ValueKey('marker $id')), findsNothing, reason: '$id');
      }
    });

    testWidgets('keeps a turned marker that reaches into the map', (
      tester,
    ) async {
      // Turned upright by the bearing, the marker reaches 50 pixels up and
      // down from its location, 40 pixels above the map. Unturned, it would
      // lie 30 pixels above the map.
      await pumpLayer(tester, [
        const Marker(
          point: Geographic(lon: 34, lat: 0),
          size: Size(100, 20),
          rotate: true,
          child: SizedBox(key: ValueKey(1), width: 100, height: 20),
        ),
        const Marker(
          point: Geographic(lon: 34, lat: 0),
          size: Size(100, 20),
          child: SizedBox(key: ValueKey(2), width: 100, height: 20),
        ),
      ], projection: _projection(bearing: 90, scale: 10));
      expect(find.byKey(const ValueKey(1)), findsOneWidget);
      expect(find.byKey(const ValueKey(2)), findsNothing);
    });

    testWidgets('keeps the state of a marker while another hides', (
      tester,
    ) async {
      Marker at(double lon, String name) => Marker(
        point: Geographic(lon: lon, lat: 0),
        size: const Size.square(50),
        child: _Stateful(name),
      );
      await pumpLayer(tester, [
        at(0, 'first'),
        at(1, 'second'),
      ], projection: _projection(scale: 10));
      final state = tester.state<_StatefulState>(
        find.byWidgetPredicate((w) => w is _Stateful && w.name == 'second'),
      );
      expect(state.firstName, 'second');
      await pumpLayer(tester, [
        at(-100, 'first'),
        at(1, 'second'),
      ], projection: _projection(scale: 10));
      // The state of the second marker, not the one of the first that it
      // would update if the markers were matched by their place.
      final after = tester.state<_StatefulState>(find.byType(_Stateful));
      expect(after, same(state));
      expect(after.firstName, 'second');
    });
  });

  group('WidgetLayer.cluster', () {
    Marker at(double lon, double lat, int id) => Marker(
      point: Geographic(lon: lon, lat: lat),
      size: const Size.square(20),
      child: SizedBox.square(key: ValueKey('marker $id'), dimension: 20),
    );

    testWidgets('shows markers close together as one cluster', (tester) async {
      await pumpLayer(
        tester,
        [at(0, 0, 1), at(3, 0, 2), at(0, 4, 3), at(10, 0, 4)],
        projection: _projection(scale: 10),
        cluster: const WidgetLayerCluster(builder: _clusterBuilder),
      );
      expect(find.text('cluster 3'), findsOneWidget);
      for (final id in [1, 2, 3]) {
        expect(find.byKey(ValueKey('marker $id')), findsNothing);
      }
      expect(find.byKey(const ValueKey('marker 4')), findsOneWidget);
      // At the center of its markers on the screen, (210, 287).
      expect(
        tester.getCenter(find.text('cluster 3')),
        offsetMoreOrLessEquals(const Offset(210, 300 - 40 / 3), epsilon: 1),
      );
    });

    testWidgets('shows every marker from maxZoom on', (tester) async {
      await pumpLayer(
        tester,
        [at(0, 0, 1), at(1, 0, 2)],
        projection: _projection(scale: 10),
        zoom: 10,
        cluster: const WidgetLayerCluster(
          builder: _clusterBuilder,
          maxZoom: 10,
        ),
      );
      expect(find.textContaining('cluster'), findsNothing);
      expect(find.byKey(const ValueKey('marker 1')), findsOneWidget);
      expect(find.byKey(const ValueKey('marker 2')), findsOneWidget);
    });

    testWidgets('leaves out a cluster outside of the map', (tester) async {
      await pumpLayer(
        tester,
        [at(-100, 0, 1), at(-101, 0, 2)],
        projection: _projection(scale: 10),
        cluster: const WidgetLayerCluster(builder: _clusterBuilder),
      );
      expect(find.textContaining('cluster'), findsNothing);
    });

    testWidgets('a tap calls onClick with the cluster', (tester) async {
      final tapped = <MarkerCluster>[];
      final markers = [at(0, 0, 1), at(2, 2, 2)];
      await pumpLayer(
        tester,
        markers,
        projection: _projection(scale: 10),
        cluster: WidgetLayerCluster(
          builder: _clusterBuilder,
          onClick: tapped.add,
        ),
      );
      await tester.tap(find.text('cluster 2'));
      expect(tapped, hasLength(1));
      final cluster = tapped.single;
      expect(cluster.markers, markers);
      expect(cluster.count, 2);
      expect(cluster.point, const Geographic(lon: 1, lat: 1));
      expect(
        cluster.bounds,
        const GeoBox(west: 0, south: 0, east: 2, north: 2),
      );
    });

    testWidgets('a tap fits the camera to the cluster by default', (
      tester,
    ) async {
      final controller = MockMapController();
      registerFallbackValue(const CameraUpdate.position());
      when(() => controller.animateCamera(any()))
          .thenAnswer((_) async => CameraAnimationResult.completed);
      await pumpLayer(
        tester,
        [at(0, 0, 1), at(2, 2, 2), at(0, 0, 3)],
        projection: _projection(scale: 10),
        mapController: controller,
        cluster: const WidgetLayerCluster(builder: _clusterBuilder),
      );
      await tester.tap(find.text('cluster 3'));
      final update =
          verify(() => controller.animateCamera(captureAny())).captured.single
              as CameraUpdateBounds;
      expect(update.bounds, const GeoBox(west: 0, south: 0, east: 2, north: 2));
    });

    testWidgets('a tap zooms in on markers at one location by default', (
      tester,
    ) async {
      final controller = MockMapController();
      registerFallbackValue(const CameraUpdate.position());
      when(() => controller.animateCamera(any()))
          .thenAnswer((_) async => CameraAnimationResult.completed);
      await pumpLayer(
        tester,
        [at(1, 1, 1), at(1, 1, 2)],
        projection: _projection(scale: 10),
        mapController: controller,
        zoom: 3,
        cluster: const WidgetLayerCluster(builder: _clusterBuilder),
      );
      await tester.tap(find.text('cluster 2'));
      final update =
          verify(() => controller.animateCamera(captureAny())).captured.single
              as CameraUpdatePosition;
      expect(update.center, const Geographic(lon: 1, lat: 1));
      expect(update.zoom, 5);
    });

    testWidgets('shows the default cluster widget', (tester) async {
      await pumpLayer(
        tester,
        [at(0, 0, 1), at(1, 0, 2)],
        projection: _projection(scale: 10),
        cluster: const WidgetLayerCluster(),
      );
      expect(find.text('2'), findsOneWidget);
      expect(
        tester.getSize(
          find.ancestor(of: find.text('2'), matching: find.byType(Positioned)),
        ),
        const Size.square(40),
      );
    });
  });
}

Widget _clusterBuilder(BuildContext context, MarkerCluster cluster) =>
    Text('cluster ${cluster.count}');

class _Stateful extends StatefulWidget {
  const _Stateful(this.name);

  final String name;

  @override
  State<_Stateful> createState() => _StatefulState();
}

class _StatefulState extends State<_Stateful> {
  /// The name of the widget that created this state.
  late final String firstName;

  @override
  void initState() {
    super.initState();
    firstName = widget.name;
  }

  @override
  Widget build(BuildContext context) => const SizedBox.square(dimension: 50);
}
