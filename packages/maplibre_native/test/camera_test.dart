import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart'
    show Alignment, Curves, EdgeInsets, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/map_renderer.dart';
import 'package:maplibre_native/src/map_state.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

import 'offscreen_target.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  setUpAll(() {
    cache = Directory.systemTemp.createTempSync('maplibre_native_test');
    // The runtime caches in the app's support directory.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
  });
  tearDownAll(() => cache.deleteSync(recursive: true));

  /// A map 200 by 100 logical pixels with an empty style, whose pitch may
  /// reach 85 degrees at every zoom, and whose bearing is free.
  Future<mln.MapHandle> create() async {
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 200, height: 100, scaleFactor: 1),
      localIdeographs: false,
      setUp: (map) async {
        await map.setStyle(
          const mln.JsonDocument.text({
            'version': 8,
            'sources': <String, Object?>{},
            'layers': <Object?>[],
          }),
        );
        await map.setOptions(
          const mln.MapOptions(
            unbounded: true,
            maxPitch: mln.PitchLimit.fixed(85),
            bearingLimit: mln.BearingLimit.free(),
          ),
        );
      },
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    return renderer.map;
  }

  /// [lngLat] in Web Mercator units of a world 1 wide, with its altitude.
  (double, double, double) mercator(Geographic lngLat) {
    final lat = lngLat.lat * math.pi / 180;
    return (
      (lngLat.lon + 180) / 360,
      0.5 - math.log(math.tan(math.pi / 4 + lat / 2)) / (2 * math.pi),
      lngLat.elev / (2 * math.pi * 6378137 * math.cos(lat)),
    );
  }

  /// Moves [map] to look at [target] from [from], as the map state does.
  Future<mln.MapSnapshot> lookAt(
    mln.MapHandle map,
    Geographic target,
    Geographic from,
  ) async {
    final view = map.getSnapshot().view;
    await map.updateCamera(
      mln.CameraUpdate(
        camera: CameraUpdateLookAt(target, from: from).toMln(
          height: view.extent.height.toDouble(),
          fieldOfView: view.camera.fieldOfView,
        ),
      ),
    );
    return map.getSnapshot();
  }

  test('a flight sends its maximum duration', () {
    final options = const CameraAnimation.fly(
      maxDuration: Duration(milliseconds: 1500),
      curve: Curves.easeIn,
    ).toMln();
    expect(options.maxDurationMs, 1500);
    expect(options.velocity, 1.2);
    expect(options.easing, Curves.easeIn.toMln());
    expect(const CameraAnimation.fly().toMln().maxDurationMs, isNull);
  });

  test('no bounds animation sends a duration of 0', () {
    expect((null as CameraAnimationEase?).toMlnBoundsAnimation().durationMs, 0);
    expect(
      const CameraAnimationEase(duration: Duration(milliseconds: 400))
          .toMlnBoundsAnimation()
          .durationMs,
      400,
    );
  });

  test('converts the parts of a camera change to movements', () {
    expect(mln.CameraChangePartFlag.none.toCameraMovements(), isEmpty);
    expect(
      (mln.CameraChangePartFlag.pan | mln.CameraChangePartFlag.bearing)
          .toCameraMovements(),
      {CameraMovement.pan, CameraMovement.rotate},
    );
    expect(
      (mln.CameraChangePartFlag.zoom | mln.CameraChangePartFlag.pitch)
          .toCameraMovements(),
      {CameraMovement.zoom, CameraMovement.pitch},
    );
  });

  test('the default camera limits are the ones of the map', () async {
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 200, height: 100, scaleFactor: 1),
      localIdeographs: false,
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    final settings = renderer.map.getSnapshot().cameraSettings;
    const options = MapOptions();
    // The map keeps the pitch in radians.
    final actual = (settings.maxPitch as mln.PitchLimitCurveVariant).value;
    final expected =
        (options.maxPitch.toMln() as mln.PitchLimitCurveVariant).value;
    expect(actual.lowZoom, expected.lowZoom);
    expect(actual.highZoom, expected.highZoom);
    expect(actual.lowPitch, closeTo(expected.lowPitch, 1e-9));
    expect(actual.highPitch, closeTo(expected.highPitch, 1e-9));
    expect(actual.curve, expected.curve);
    expect(settings.bearing, options.bearingLimit.toMln());
  });

  test('pitch and bearing limits follow the zoom', () async {
    final map = await create();
    const options = MapOptions();
    await map.setOptions(
      mln.MapOptions(
        maxPitch: options.maxPitch.toMln(),
        bearingLimit: options.bearingLimit.toMln(),
      ),
    );
    Future<CameraPosition> jump(double zoom) async {
      await map.updateCamera(
        mln.CameraUpdate(
          camera: CameraUpdatePosition(
            zoom: zoom,
            bearing: 30,
            pitch: 45,
          ).toMln(),
        ),
      );
      return map.getSnapshot().view.camera.toCameraPosition();
    }

    final world = await jump(2);
    expect(world.pitch, closeTo(0, 1e-6));
    expect(world.bearing, closeTo(0, 1e-6));
    final street = await jump(17);
    expect(street.pitch, closeTo(45, 1e-6));
    expect(street.bearing, closeTo(30, 1e-6));
  });

  test('a fixed pitch limit and a locked bearing reach the map', () async {
    final map = await create();
    await map.setOptions(
      mln.MapOptions(
        maxPitch: const PitchLimit.fixed(20).toMln(),
        bearingLimit: const BearingLimit.locked(90).toMln(),
      ),
    );
    await map.updateCamera(
      mln.CameraUpdate(
        camera: const CameraUpdatePosition(
          zoom: 17,
          bearing: 30,
          pitch: 45,
        ).toMln(),
      ),
    );
    final camera = map.getSnapshot().view.camera.toCameraPosition();
    expect(camera.pitch, closeTo(20, 1e-6));
    expect(camera.bearing, closeTo(90, 1e-6));
  });

  test('the default field of view is the one of the map', () async {
    final map = await create();
    expect(
      map.getSnapshot().view.camera.fieldOfView,
      closeTo(CameraPosition.defaultFieldOfView, 1e-9),
    );
  });

  test('field of view and center altitude reach the map', () async {
    final map = await create();
    await map.updateCamera(
      mln.CameraUpdate(
        camera: const CameraUpdatePosition(
          center: Geographic(lon: 11, lat: 47),
          zoom: 10,
          fieldOfView: 60,
          centerAltitude: 1500,
        ).toMln(),
      ),
    );
    final camera = map.getSnapshot().view.camera.toCameraPosition();
    expect(camera.fieldOfView, closeTo(60, 1e-6));
    expect(camera.centerAltitude, closeTo(1500, 1e-6));
  });

  for (final (name, target, from) in [
    (
      'from the south',
      const Geographic(lon: 11, lat: 47, elev: 500),
      const Geographic(lon: 11, lat: 46.9, elev: 3000),
    ),
    (
      'from the northeast',
      const Geographic(lon: 11, lat: 47),
      const Geographic(lon: 11.05, lat: 47.05, elev: 2000),
    ),
    (
      'across the antimeridian',
      const Geographic(lon: 179.99, lat: 0),
      const Geographic(lon: -179.99, lat: 0, elev: 1000),
    ),
  ]) {
    test('lookAt puts the camera at its position, $name', () async {
      final map = await create();
      final snapshot = await lookAt(map, target, from);
      final camera = snapshot.view.camera;
      expect(camera.center.latitude, closeTo(target.lat, 1e-9));
      expect(camera.centerAltitude, closeTo(target.elev, 1e-6));
      final position = snapshot.freeCamera.position;
      final (x, y, z) = mercator(from);
      // The free camera is on the world copy of the center.
      expect((position.x - x + 0.5) % 1 - 0.5, closeTo(0, 1e-9));
      expect(position.y, closeTo(y, 1e-9));
      expect(position.z, closeTo(z, 1e-9));
    });
  }

  test('padding and focus put the center on a pitched, turned map', () async {
    final map = await create();
    const center = Geographic(lon: 11, lat: 47);
    await map.setOptions(
      mln.MapOptions(
        padding: const EdgeInsets.only(top: 30, right: 100).toMln(),
      ),
    );
    await map.updateCamera(
      mln.CameraUpdate(
        camera: const CameraUpdatePosition(
          center: center,
          zoom: 10,
          bearing: 30,
          pitch: 60,
        ).toMln(),
      ),
    );
    var pixel = map.pixelsForLatLngs([center.toMln()]).single;
    // The middle of the 100 by 70 pixels inside the padding.
    expect(pixel.x, closeTo(50, 1e-6));
    expect(pixel.y, closeTo(65, 1e-6));

    await map.updateCamera(
      mln.CameraUpdate(
        camera: const CameraUpdatePosition(focus: Alignment(-0.5, 0.5)).toMln(),
      ),
    );
    pixel = map.pixelsForLatLngs([center.toMln()]).single;
    // A quarter from the left and three quarters down that area.
    expect(pixel.x, closeTo(25, 1e-6));
    expect(pixel.y, closeTo(82.5, 1e-6));
    expect(
      map.getSnapshot().view.camera.focus.toAlignment(),
      const Alignment(-0.5, 0.5),
    );
  });

  test('a focus outside the area and negative insets are clamped', () async {
    final map = await create();
    await map.setOptions(
      mln.MapOptions(
        padding: const EdgeInsets.only(top: 10, bottom: -20).toMln(),
      ),
    );
    await map.updateCamera(
      mln.CameraUpdate(
        camera: const CameraUpdatePosition(focus: Alignment(-3, 1.2)).toMln(),
      ),
    );
    final snapshot = map.getSnapshot();
    expect(snapshot.view.camera.focus.toAlignment(), Alignment.bottomLeft);
    expect(snapshot.view.viewport.padding.bottom, 0);
    expect(snapshot.view.viewport.padding.top, 10);
  });

  test('a padding change keeps the center or the picture', () async {
    final map = await create();
    const center = Geographic(lon: 11, lat: 47);
    await map.updateCamera(
      const mln.CameraUpdate(
        camera: mln.CameraOptions(
          center: mln.LatLng(latitude: 47, longitude: 11),
          zoom: 10,
        ),
      ),
    );
    await map.setOptions(
      mln.MapOptions(
        padding: const EdgeInsets.only(left: 100).toMln(),
        paddingKeep: PaddingKeep.picture.toMln(),
      ),
    );
    var pixel = map.pixelsForLatLngs([center.toMln()]).single;
    // The picture stays: the old center draws where it did.
    expect(pixel.x, closeTo(100, 1e-6));
    expect(pixel.y, closeTo(50, 1e-6));

    await map.setOptions(
      mln.MapOptions(
        padding: const EdgeInsets.only(right: 100).toMln(),
        paddingKeep: PaddingKeep.center.toMln(),
      ),
    );
    final newCenter = map.getSnapshot().view.camera.center;
    pixel = map.pixelsForLatLngs([newCenter]).single;
    // The center moves to the middle of the new visible area.
    expect(pixel.x, closeTo(50, 1e-6));
  });

  test('a fit around a center keeps the center', () async {
    final map = await create();
    const center = Geographic(lon: 10, lat: 47);
    final camera = await map.cameraForArea(
      mln.CameraFitArea.bounds(
        const GeoBox(west: 10, south: 47, east: 11, north: 47.5).toMln(),
      ),
      fitOptions: mln.CameraFitOptions(center: center.toMln()),
    );
    expect(camera.center!.longitude, closeTo(center.lon, 1e-9));
    expect(camera.center!.latitude, closeTo(center.lat, 1e-9));
    await map.updateCamera(mln.CameraUpdate(camera: camera));
    final corner = map.pixelsForLatLngs([
      const mln.LatLng(latitude: 47.5, longitude: 11),
    ]).single;
    // The far corner of the bounds is inside the map.
    expect(corner.x, inInclusiveRange(100, 200 + 1e-6));
    expect(corner.y, inInclusiveRange(-1e-6, 50));
  });

  test('the globe pan mode and camera projection reach the map', () async {
    final map = await create();
    await map.setOptions(
      mln.MapOptions(
        globePanMode: GlobePanMode.trackball.toMln(),
        cameraProjection: const CameraProjection.oblique(
          heightOffset: Offset(0.5, -0.5),
        ).toMln(),
      ),
    );
    final snapshot = map.getSnapshot();
    expect(snapshot.cameraSettings.globePanMode, mln.GlobePanMode.trackball);
    expect(
      snapshot.view.viewport.cameraProjection,
      const mln.CameraProjection.oblique(
        mln.ObliqueProjection(heightOffset: mln.ScreenPoint(x: 0.5, y: -0.5)),
      ),
    );
    await map.setOptions(
      mln.MapOptions(
        cameraProjection: const CameraProjection.perspective().toMln(),
      ),
    );
    expect(
      map.getSnapshot().view.viewport.cameraProjection,
      const mln.CameraProjection.perspective(),
    );
  });

  test('the default tile loading is the one of a new map', () async {
    final map = await create();
    final tile = map.getSnapshot().tile;
    const defaults = TileLoading();
    expect(tile.prefetchZoomDelta, defaults.prefetchZoomDelta);
    expect(tile.lodZoomTolerance, defaults.lodZoomTolerance);
    expect(tile.lodZoomShift, defaults.lodZoomShift);
  });

  test('the map takes every tile setting that passes the guard', () async {
    final map = await create();
    const tiles = TileLoading(
      prefetchZoomDelta: 255,
      lodZoomTolerance: -1000000000,
      lodZoomShift: -1000000000,
    );
    expect(MapLibreMapStateNative.isValidTileLoading(tiles), isTrue);
    await map.setOptions(
      mln.MapOptions(
        prefetchZoomDelta: tiles.prefetchZoomDelta,
        lodZoomTolerance: tiles.lodZoomTolerance.clamp(0, double.infinity),
        lodZoomShift: tiles.lodZoomShift,
      ),
    );
    expect(map.getSnapshot().tile.prefetchZoomDelta, 255);
  });

  test('the guard logs tile settings that mln-rs rejects', () {
    final messages = <MapLogMessage>[];
    MapLibreLog.onMessage = messages.add;
    addTearDown(() => MapLibreLog.onMessage = null);
    for (final tiles in [
      const _Tiles(prefetchZoomDelta: -1),
      const _Tiles(prefetchZoomDelta: 256),
      const _Tiles(lodZoomTolerance: double.nan),
      const _Tiles(lodZoomTolerance: double.infinity),
      const _Tiles(lodZoomShift: double.negativeInfinity),
    ]) {
      expect(MapLibreMapStateNative.isValidTileLoading(tiles), isFalse);
    }
    expect(messages, hasLength(5));
    expect(messages.first.message, contains('MapOptions.tiles'));
  });

  test('the north orientation turns where north draws', () async {
    final map = await create();
    await map.setOptions(
      mln.MapOptions(northOrientation: NorthOrientation.right.toMln()),
    );
    expect(
      map.getSnapshot().view.viewport.northOrientation,
      mln.NorthOrientation.right,
    );
    final center = map.pixelsForLatLngs(const [
      mln.LatLng(latitude: 0, longitude: 0),
    ]).single;
    final north = map.pixelsForLatLngs(const [
      mln.LatLng(latitude: 10, longitude: 0),
    ]).single;
    // North is to the right of the center, at the same height.
    expect(north.x, greaterThan(center.x));
    expect(north.y, closeTo(center.y, 0.01));
  });

  test('the standard momentum is the one of a new map', () async {
    final map = await create();
    final defaults = map.getSnapshot().cameraSettings.momentum;
    void expectAxis(mln.AxisMomentum actual, AxisMomentum expected) {
      final mapped = expected.toMln();
      expect(actual.minSpeed, mapped.minSpeed);
      expect(actual.maxSpeed, mapped.maxSpeed);
      expect(actual.maxDistance, mapped.maxDistance);
      final friction = (actual.data as mln.AxisMomentumDataFriction).value;
      expect(friction, (mapped.data as mln.AxisMomentumDataFriction).value);
    }

    const momentum = CameraMomentum();
    expectAxis(defaults.pan, momentum.pan);
    expectAxis(defaults.zoom, momentum.zoom);
    expectAxis(defaults.bearing, momentum.bearing);
    expectAxis(defaults.pitch, momentum.pitch);
  });

  test('a momentum per axis reaches the map', () async {
    final map = await create();
    await map.setOptions(
      const mln.MapOptions().copyWith(
        momentum: const CameraMomentum.none(
          pan: AxisMomentum.curve(
            referenceSpeed: 1000,
            duration: Duration(milliseconds: 400),
            maxDistance: 300,
          ),
        ).toMln(),
      ),
    );
    final momentum = map.getSnapshot().cameraSettings.momentum;
    expect(momentum.zoom.data, isA<mln.AxisMomentumDataNone>());
    expect(momentum.bearing.data, isA<mln.AxisMomentumDataNone>());
    expect(momentum.pan.maxDistance, 300);
    final curve = (momentum.pan.data as mln.AxisMomentumDataCurve).value;
    expect(curve.referenceSpeed, 1000);
    expect(curve.durationMs, 400);
    expect(curve.easing.x1, Curves.easeOutCubic.a);
  });

  test('the standard elasticity, detents and notches are the ones of a new '
      'map', () async {
    final map = await create();
    final settings = map.getSnapshot().cameraSettings;
    expect(settings.elasticity, const CameraElasticity().toMln());
    expect(settings.detents, const CameraDetents().toMln());
    expect(settings.notches, const CameraNotches().toMln());
  });

  test('elasticity, detents and notches reach the map', () async {
    final map = await create();
    await map.setOptions(
      const mln.MapOptions().copyWith(
        elasticity: const CameraElasticity.none(
          zoom: AxisElasticity(
            maxOverscroll: 0.5,
            response: Duration(milliseconds: 200),
          ),
        ).toMln(),
        detents: const CameraDetents.none(
          zoom: AxisDetent(
            spacing: 1,
            width: 0.1,
            strength: 0.5,
            snapTolerance: 0.2,
          ),
        ).toMln(),
        notches: const CameraNotches.none(
          pitch: [AxisNotch(spacing: 15, kind: 3)],
        ).toMln(),
      ),
    );
    final settings = map.getSnapshot().cameraSettings;
    expect(settings.elasticity.pan.maxOverscroll, 0);
    expect(settings.elasticity.zoom.maxOverscroll, 0.5);
    expect(settings.elasticity.zoom.responseMs, 200);
    expect(settings.detents.bearing.spacing, 0);
    expect(settings.detents.zoom.snapTolerance, 0.2);
    expect(settings.detents.zoom.snapDurationMs, 300);
    expect(settings.notches.bearing.notches, isEmpty);
    expect(settings.notches.pitch.notches.single.kind, 3);
  });

  test('lookAt from right above keeps the bearing', () async {
    final map = await create();
    await map.updateCamera(
      const mln.CameraUpdate(camera: mln.CameraOptions(bearing: 30)),
    );
    final snapshot = await lookAt(
      map,
      const Geographic(lon: 11, lat: 47),
      const Geographic(lon: 11, lat: 47, elev: 1000),
    );
    expect(snapshot.view.camera.bearing, closeTo(30, 1e-6));
    expect(snapshot.view.camera.pitch, closeTo(0, 1e-6));
  });

  test('lookAt from the target throws', () {
    expect(
      () => const CameraUpdateLookAt(
        Geographic(lon: 1, lat: 2),
        from: Geographic(lon: 1, lat: 2),
      ).toMln(height: 100, fieldOfView: 36.87),
      throwsArgumentError,
    );
  });

  test('bounds for a camera across the antimeridian span it', () async {
    final map = await create();
    final bounds = (await map.latLngBoundsForCamera(
      const CameraUpdatePosition(
        center: Geographic(lon: 180, lat: 0),
        zoom: 3,
      ).toMln(),
    )).toGeoBox();
    expect(bounds.spansAntimeridian, isTrue);
    expect(bounds.west, closeTo(180 - bounds.width / 2, 1e-6));
    expect(bounds.width, lessThan(90));
  });

  test('a fit to bounds across the antimeridian zooms in on them', () async {
    final map = await create();
    final camera = await map.cameraForArea(
      mln.CameraFitArea.bounds(
        const GeoBox(west: 179, south: -1, east: -179, north: 1).toMln(),
      ),
    );
    expect(camera.center!.longitude.abs(), closeTo(180, 1e-6));
    expect(camera.zoom, greaterThan(5));
  });

  test('bounds around the whole world span it once', () {
    final bounds = const mln.LatLngBounds(
      southwest: mln.LatLng(latitude: -80, longitude: -200),
      northeast: mln.LatLng(latitude: 80, longitude: 200),
    ).toGeoBox();
    expect(bounds.west, -180);
    expect(bounds.east, 180);
  });
}

/// Tile settings that skip the asserts of [TileLoading].
class _Tiles implements TileLoading {
  const _Tiles({
    this.prefetchZoomDelta = 4,
    this.lodZoomTolerance = 2.5,
    this.lodZoomShift = 0,
  });

  @override
  final int prefetchZoomDelta;
  @override
  final double lodZoomTolerance;
  @override
  final double lodZoomShift;
  @override
  bool get cache => true;
}
