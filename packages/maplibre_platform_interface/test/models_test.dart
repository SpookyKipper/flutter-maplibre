import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

// Equal values from separate calls, which const would canonicalize into one
// instance.
MapStyle _url(String url) => MapStyle.url(url);
MapStyle _json(String json) => MapStyle.json(json);
CameraUpdate _position(double zoom) => CameraUpdate.position(zoom: zoom);
CameraUpdate _bounds(double north) => CameraUpdate.bounds(
  GeoBox(west: -10, south: -5, east: 10, north: north),
  margin: const EdgeInsets.all(8),
);
MapOptions _options(String asset) => MapOptions(
  style: MapStyle.asset(asset),
  initCamera: _position(3),
  maxBounds: const GeoBox(west: 0, south: 0, east: 1, north: 1),
);

void main() {
  group('MapStyle', () {
    test('compares by type and value', () {
      expect(_url('a'), _url('a'));
      expect(_url('a').hashCode, _url('a').hashCode);
      expect(_json('{}'), _json('{}'));
      expect(const MapStyle.url('a'), isNot(const MapStyle.url('b')));
      expect(const MapStyle.url('a'), isNot(const MapStyle.asset('a')));
      expect(const MapStyle.asset('a'), isNot(const MapStyle.file('a')));
    });

    test('demo is the MapLibre demo style', () {
      expect(
        MapStyle.demo,
        isA<MapStyleUrl>().having(
          (style) => style.url,
          'url',
          'https://demotiles.maplibre.org/style.json',
        ),
      );
      expect(const MapOptions().style, MapStyle.demo);
    });

    test('north orientation and tile loading compare by value', () {
      const options = MapOptions();
      expect(options.northOrientation, NorthOrientation.up);
      expect(options.tiles, const TileLoading());
      expect(
        const MapOptions(northOrientation: NorthOrientation.right),
        isNot(options),
      );
      expect(
        const MapOptions(tiles: TileLoading(lodZoomShift: -1)),
        const MapOptions(tiles: TileLoading(lodZoomShift: -1)),
      );
      expect(
        const MapOptions(tiles: TileLoading(lodZoomShift: -1)).hashCode,
        const MapOptions(tiles: TileLoading(lodZoomShift: -1)).hashCode,
      );
      for (final tiles in const [
        TileLoading(prefetchZoomDelta: 0),
        TileLoading(lodZoomTolerance: 0),
        TileLoading(lodZoomShift: 1),
        TileLoading(cache: false),
      ]) {
        expect(MapOptions(tiles: tiles), isNot(options));
      }
    });

    test('camera view options compare by value', () {
      const options = MapOptions();
      expect(options.paddingKeep, PaddingKeep.center);
      expect(options.globePanMode, GlobePanMode.turntable);
      expect(options.cameraProjection, const CameraProjection.perspective());
      expect(
        const MapOptions(paddingKeep: PaddingKeep.picture),
        isNot(options),
      );
      expect(
        const MapOptions(globePanMode: GlobePanMode.trackball),
        isNot(options),
      );
      const oblique = MapOptions(
        cameraProjection: CameraProjection.oblique(heightOffset: Offset(1, -1)),
      );
      expect(oblique, isNot(options));
      expect(
        oblique,
        const MapOptions(
          cameraProjection: CameraProjectionOblique(
            heightOffset: Offset(1, -1),
          ),
        ),
      );
      expect(
        oblique.hashCode,
        const MapOptions(
          cameraProjection: CameraProjection.oblique(
            heightOffset: Offset(1, -1),
          ),
        ).hashCode,
      );
      expect(
        const CameraProjection.oblique(),
        isA<CameraProjectionOblique>().having(
          (projection) => projection.heightOffset,
          'heightOffset',
          const Offset(0, -1),
        ),
      );
      expect(
        const CameraProjection.oblique().toString(),
        'CameraProjection.oblique(heightOffset: Offset(0.0, -1.0))',
      );
      expect(
        const CameraProjection.perspective().toString(),
        'CameraProjection.perspective()',
      );
    });
  });

  group('CameraUpdate', () {
    const bounds = GeoBox(west: -10, south: -5, east: 10, north: 5);

    test('position compares by value', () {
      expect(const CameraUpdate.position(), const CameraUpdatePosition());
      expect(_position(3), _position(3));
      expect(_position(3).hashCode, _position(3).hashCode);
      expect(
        const CameraUpdate.position(zoom: 3),
        isNot(const CameraUpdate.position(zoom: 4)),
      );
      expect(
        const CameraUpdate.position(anchor: Offset(1, 2)),
        isNot(const CameraUpdate.position(anchor: Offset(2, 1))),
      );
    });

    test('bounds compares by value', () {
      expect(_bounds(5), _bounds(5));
      expect(_bounds(5).hashCode, _bounds(5).hashCode);
      expect(
        const CameraUpdate.bounds(bounds),
        isNot(const CameraUpdate.bounds(bounds, pitch: 30)),
      );
      expect(
        const CameraUpdate.bounds(bounds),
        isNot(const CameraUpdate.bounds(bounds, maxZoom: 10)),
      );
      expect(
        const CameraUpdate.bounds(bounds),
        isNot(
          const CameraUpdate.bounds(
            GeoBox(west: -10, south: -5, east: 10, north: 6),
          ),
        ),
      );
    });

    test('fits compare by margin, focus and center', () {
      expect(
        const CameraUpdate.bounds(bounds, margin: EdgeInsets.all(8)),
        isNot(const CameraUpdate.bounds(bounds)),
      );
      expect(
        const CameraUpdate.bounds(bounds, focus: Alignment(0, 0.5)),
        isNot(const CameraUpdate.bounds(bounds)),
      );
      expect(
        const CameraUpdate.position(focus: Alignment(0, 0.5)),
        isNot(const CameraUpdate.position()),
      );
      const center = Geographic(lon: 1, lat: 2);
      expect(
        const CameraUpdate.bounds(bounds, center: center),
        isNot(const CameraUpdate.bounds(bounds)),
      );
      expect(
        const CameraUpdate.points([center], center: center),
        const CameraUpdate.points([center], center: center),
      );
      expect(
        const CameraUpdate.geometry(Point(center), center: center).hashCode,
        const CameraUpdate.geometry(Point(center), center: center).hashCode,
      );
      expect(
        const CameraUpdate.bounds(bounds, focus: Alignment(0, 0.5)).toString(),
        contains('focus: Alignment(0.0, 0.5)'),
      );
      expect(
        const CameraUpdate.points([Geographic(lon: 1, lat: 2)]).toString(),
        contains('margin: EdgeInsets.zero'),
      );
    });

    test('points compare by their list and fit into their bounds', () {
      const points = CameraUpdate.points([
        Geographic(lon: 4, lat: -2),
        Geographic(lon: -3, lat: 7),
        Geographic(lon: 1, lat: 1),
      ]);
      expect(
        points,
        CameraUpdatePoints(
          List.of(const [
            Geographic(lon: 4, lat: -2),
            Geographic(lon: -3, lat: 7),
            Geographic(lon: 1, lat: 1),
          ]),
        ),
      );
      expect(
        points,
        isNot(const CameraUpdate.points([Geographic(lon: 4, lat: -2)])),
      );
      expect(
        (points as CameraUpdateFit).bounds,
        const GeoBox(west: -3, south: -2, east: 4, north: 7),
      );
      expect(() => const CameraUpdatePoints([]).bounds, throwsArgumentError);
    });

    test('geometry fits into its bounds', () {
      final update = CameraUpdate.geometry(
        LineString.from(const [
          Geographic(lon: 2, lat: 3),
          Geographic(lon: -1, lat: 8),
        ]),
      );
      expect(
        (update as CameraUpdateFit).bounds,
        const GeoBox(west: -1, south: 3, east: 2, north: 8),
      );
    });

    test('a camera turns into the update that restores it', () {
      const camera = CameraPosition(
        center: Geographic(lon: 1, lat: 2),
        zoom: 3,
        bearing: 4,
        pitch: 5,
        roll: 6,
        focus: Alignment(0.5, -0.5),
        fieldOfView: 8,
        centerAltitude: 9,
      );
      expect(
        camera.toCameraUpdate(),
        const CameraUpdate.position(
          center: Geographic(lon: 1, lat: 2),
          zoom: 3,
          bearing: 4,
          pitch: 5,
          roll: 6,
          focus: Alignment(0.5, -0.5),
          fieldOfView: 8,
          centerAltitude: 9,
        ),
      );
    });

    test('lookAt compares by its positions', () {
      const target = Geographic(lon: 1, lat: 2, elev: 3);
      const from = Geographic(lon: 4, lat: 5, elev: 6);
      expect(
        const CameraUpdate.lookAt(target, from: from),
        const CameraUpdate.lookAt(target, from: from),
      );
      expect(
        const CameraUpdate.lookAt(target, from: from),
        isNot(const CameraUpdate.lookAt(from, from: target)),
      );
    });

    test('is not set by default, so the style camera applies', () {
      expect(const MapOptions().initCamera, isNull);
    });
  });

  group('CameraAnimation', () {
    test('defaults to a 300 ms ease', () {
      expect(const CameraAnimation.ease(), const CameraAnimationEase());
      expect(
        (const CameraAnimation.ease() as CameraAnimationEase).duration,
        const Duration(milliseconds: 300),
      );
      expect(const CameraAnimation.ease().curve, Curves.ease);
    });

    test('compares by value', () {
      expect(
        const CameraAnimation.fly(speed: 2),
        isNot(const CameraAnimation.fly()),
      );
      expect(
        const CameraAnimation.fly(peakZoom: 3),
        const CameraAnimationFly(peakZoom: 3),
      );
      expect(
        const CameraAnimation.ease(),
        isNot(const CameraAnimation.ease(curve: Curves.easeIn)),
      );
    });
  });

  group('MapOptions', () {
    test('compares by value', () {
      expect(_options('style.json'), _options('style.json'));
      expect(_options('style.json').hashCode, _options('style.json').hashCode);
      expect(_options('style.json'), isNot(_options('other.json')));
      expect(
        const MapOptions(),
        isNot(const MapOptions(style: MapStyle.asset('style.json'))),
      );
    });

    test('compares camera limits by value', () {
      // Built at run time, so that equal values are separate instances.
      PitchLimit curve(double highPitch) => PitchLimit.curve(
        highPitch: highPitch,
        easing: Cubic(0, 0, 1, highPitch / 60),
      );
      expect(curve(60), curve(60));
      expect(curve(60).hashCode, curve(60).hashCode);
      expect(curve(60), isNot(curve(30)));
      expect(curve(60), isNot(PitchLimit.standard));
      final fixed = [
        for (final p in [85.0, 85.0]) PitchLimit.fixed(p),
      ];
      expect(fixed.first, fixed.last);
      expect(fixed.first.hashCode, fixed.last.hashCode);
      expect(fixed.first, isNot(curve(85)));

      final locked = [
        for (final b in [90.0, 90.0]) BearingLimit.locked(b),
      ];
      expect(locked.first, locked.last);
      expect(locked.first.hashCode, locked.last.hashCode);
      final below = [
        for (final z in [4.0, 4.0]) BearingLimit.lockedBelow(zoom: z),
      ];
      expect(below.first, below.last);
      expect(below.first.hashCode, below.last.hashCode);
      expect(below.first, isNot(BearingLimit.standard));
      expect(const BearingLimit.free(), const BearingLimitFree());
      expect(
        const BearingLimit.free().hashCode,
        const BearingLimitFree().hashCode,
      );
      expect(locked.first, isNot(const BearingLimit.free()));
    });

    test('limits the camera as mln-rs by default', () {
      const options = MapOptions();
      final pitch = options.maxPitch as PitchLimitCurve;
      expect(
        (pitch.lowZoom, pitch.highZoom, pitch.lowPitch, pitch.highPitch),
        (3, 16, 0, 60),
      );
      expect(
        (pitch.easing.a, pitch.easing.b, pitch.easing.c, pitch.easing.d),
        (0.42, 0, 0.58, 1),
      );
      final bearing = options.bearingLimit as BearingLimitLockedBelow;
      expect((bearing.zoom, bearing.bearing), (5.5, 0));
      expect(options, isNot(const MapOptions(bearingLimit: .free())));
      expect(options, isNot(const MapOptions(maxPitch: .fixed(60))));
      expect(
        options,
        isNot(const MapOptions(textLanguage: Locale('sr', 'Cyrl'))),
      );
    });

    test('draws CJK with the device fonts by default, as gl-js', () {
      expect(const MapOptions().localIdeographs, isTrue);
    });

    test('compares the style transition curve by its control points', () {
      // Cubic compares by identity.
      MapOptions options(double a) =>
          MapOptions(styleTransitionCurve: Cubic(a, 0, 0.5, 1));
      expect(options(0.2), options(0.2));
      expect(options(0.2).hashCode, options(0.2).hashCode);
      expect(options(0.2), isNot(options(0.3)));
    });

    test('compares the bounds animation', () {
      const animated = MapOptions(
        boundsAnimation: CameraAnimationEase(duration: Duration(seconds: 1)),
      );
      expect(
        animated,
        const MapOptions(
          boundsAnimation: CameraAnimationEase(duration: Duration(seconds: 1)),
        ),
      );
      expect(animated, isNot(const MapOptions()));
    });

    test('compares the rendering options', () {
      const options = MapOptions(
        maxFrameRate: 30,
        loadColor: Color(0xFF000000),
        terrainSkirts: false,
        terrainDrapeMemoryLimit: 1 << 26,
      );
      expect(
        options,
        const MapOptions(
          maxFrameRate: 30,
          loadColor: Color(0xFF000000),
          terrainSkirts: false,
          terrainDrapeMemoryLimit: 1 << 26,
        ),
      );
      expect(options, isNot(const MapOptions()));
      expect(() => MapOptions(maxFrameRate: 0), throwsAssertionError);
    });

    test('compares the local ideographs', () {
      const glyphs = MapOptions(localIdeographs: false);
      expect(glyphs, const MapOptions(localIdeographs: false));
      expect(
        glyphs.hashCode,
        const MapOptions(localIdeographs: false).hashCode,
      );
      expect(glyphs, isNot(const MapOptions()));
    });

    test('compares the fallback fonts by value', () {
      // New lists every time, to compare them by value.
      MapOptions fonts() => MapOptions(
        fallbackFonts: [
          const FontFace(url: 'https://example.com/a.ttf'),
          FontFace(
            url: 'https://example.com/b.ttf',
            unicodeRange: List.of(const ['U+0900']),
          ),
        ],
      );
      expect(fonts(), fonts());
      expect(fonts().hashCode, fonts().hashCode);
      expect(fonts(), isNot(const MapOptions()));
      expect(const MapOptions(systemFonts: false), isNot(const MapOptions()));
    });
  });

  group('FontFace', () {
    test('compares by value', () {
      const font = FontFace(url: 'https://example.com/a.ttf');
      expect(font, font);
      expect(font, const FontFace(url: 'https://example.com/a.ttf'));
      expect(
        font,
        isNot(
          const FontFace(
            url: 'https://example.com/a.ttf',
            unicodeRange: ['U+0900'],
          ),
        ),
      );
      expect(
        font.toString(),
        'FontFace(url: https://example.com/a.ttf, unicodeRange: [])',
      );
      const asset = FontFace.asset('fonts/a.ttf');
      expect(asset, const FontFace.asset('fonts/a.ttf'));
      expect(asset.hashCode, const FontFace.asset('fonts/a.ttf').hashCode);
      expect(asset, isNot(const FontFace(url: 'fonts/a.ttf')));
      expect(asset.toString(), 'FontFace.asset(fonts/a.ttf, unicodeRange: [])');
    });
  });

  group('CameraPosition', () {
    const camera = CameraPosition(
      center: Geographic(lon: 12, lat: 2),
      zoom: 2,
      bearing: 213,
      pitch: 12,
    );

    test('compares by value', () {
      expect(
        camera,
        const CameraPosition(
          center: Geographic(lon: 12, lat: 2),
          zoom: 2,
          bearing: 213,
          pitch: 12,
        ),
      );
      for (final other in const [
        CameraPosition(
          center: Geographic(lon: 13, lat: 2),
          zoom: 2,
          bearing: 213,
          pitch: 12,
        ),
        CameraPosition(
          center: Geographic(lon: 12, lat: 2),
          zoom: 3,
          bearing: 213,
          pitch: 12,
        ),
        CameraPosition(
          center: Geographic(lon: 12, lat: 2),
          zoom: 2,
          bearing: 0,
          pitch: 12,
        ),
        CameraPosition(
          center: Geographic(lon: 12, lat: 2),
          zoom: 2,
          bearing: 213,
          pitch: 0,
        ),
      ]) {
        expect(camera, isNot(other));
      }
    });

    test('toString names every value', () {
      expect(
        camera.toString(),
        'CameraPosition(center: Geographic(lon: 12.0, lat: 2.0), zoom: 2.0, '
        'bearing: 213.0, pitch: 12.0, roll: 0.0, focus: Alignment.center, '
        'fieldOfView: 36.86989764584402, centerAltitude: 0.0)',
      );
    });
  });

  group('RenderedFeature', () {
    test('geometryFromJson parses GeoJSON geometries', () {
      final point = RenderedFeature.geometryFromJson({
        'type': 'Point',
        'coordinates': [1.5, 2.5],
      });
      expect(point, isA<Point>());
      expect((point! as Point).position, const Geographic(lon: 1.5, lat: 2.5));
      expect(
        RenderedFeature.geometryFromJson({
          'type': 'LineString',
          'coordinates': [
            [0, 0],
            [1, 1],
          ],
        }),
        isA<LineString>(),
      );
      expect(RenderedFeature.geometryFromJson(null), isNull);
      expect(RenderedFeature.geometryFromJson({'type': 'Unknown'}), isNull);
      expect(RenderedFeature.geometryFromJson('Point'), isNull);
    });

    test('compares by ID, source, and layer, not by properties', () {
      const feature = RenderedFeature(
        id: 1,
        properties: {'name': 'a'},
        sourceId: 'source',
        sourceLayer: 'layer',
      );
      const sameFeature = RenderedFeature(
        id: 1,
        properties: {'name': 'b'},
        sourceId: 'source',
        sourceLayer: 'layer',
      );
      expect(feature, sameFeature);
      expect(feature.hashCode, sameFeature.hashCode);
      expect(
        feature,
        isNot(const RenderedFeature(id: 2, properties: {}, sourceId: 'source')),
      );
      expect(
        feature,
        isNot(const RenderedFeature(id: 1, properties: {}, sourceId: 'other')),
      );
      expect(
        feature,
        isNot(
          const RenderedFeature(
            id: 1,
            properties: {},
            sourceId: 'source',
            sourceLayer: 'layer',
            layerId: 'roads',
          ),
        ),
      );
    });

    test('toString names every value', () {
      const feature = RenderedFeature(
        id: 'x',
        properties: {'name': 'a'},
        sourceId: 'source',
      );
      expect(
        feature.toString(),
        'RenderedFeature(id: x, properties: {name: a}, geometry: null, '
        'sourceId: source, sourceLayer: null, layerId: null)',
      );
    });
  });

  group('MapGestures', () {
    test('turns every gesture on by default and off with none', () {
      const all = MapGestures();
      const none = MapGestures.none();
      List<Object?> values(MapGestures g) => [
        g.mouseDrag,
        g.pinch,
        g.scrollWheel,
        g.doubleTap,
        g.doubleTapDrag,
        g.twoFingerTap,
        g.secondaryDrag,
        g.twoFingerDrag,
        g.boxZoom,
        g.keyboard,
      ];
      expect(values(all), everyElement(isNotNull));
      expect(values(none), everyElement(isNull));
      expect(all.doubleTap, const TapZoomGesture(zoomLevels: 1));
      expect(all.twoFingerTap, const TapZoomGesture(zoomLevels: -1));
      expect(
        const MapGestures.none(drag: DragGesture()),
        const MapGestures(
          pinch: null,
          scrollWheel: null,
          doubleTap: null,
          doubleTapDrag: null,
          twoFingerTap: null,
          secondaryDrag: null,
          twoFingerDrag: null,
          boxZoom: null,
          keyboard: null,
        ),
      );
    });

    test('compares by value', () {
      const a = MapGestures(pinch: PinchGesture(rotateThreshold: 0));
      // A non-constant instance, to compare by value and not by identity.
      final b = MapGestures(pinch: PinchGesture(rotateThreshold: zero()));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const MapGestures()));
      expect(a.toString(), contains('rotateThreshold: 0'));
      expect(
        const MapGestures(scrollWheel: null).toString(),
        contains('scrollWheel: null'),
      );
    });

    test('cooperative turns every gesture on by default', () {
      const gestures = MapGestures.cooperative();
      expect(gestures, isA<CooperativeGestures>());
      expect([
        gestures.mouseDrag,
        gestures.pinch,
        gestures.scrollWheel,
        gestures.doubleTap,
        gestures.doubleTapDrag,
        gestures.twoFingerTap,
        gestures.secondaryDrag,
        gestures.twoFingerDrag,
        gestures.boxZoom,
        gestures.keyboard,
      ], everyElement(isNotNull));
      expect(const MapGestures(), isA<DirectGestures>());
      expect(const MapGestures.none(), isA<DirectGestures>());
    });

    test('cooperative compares by value, apart from the hint builder', () {
      Widget a(BuildContext context, CooperativeHint hint, String text) =>
          Text(text);
      Widget b(BuildContext context, CooperativeHint hint, String text) =>
          Text(hint.name);
      final first = MapGestures.cooperative(
        touchHint: 'a',
        hintDuration: Duration(milliseconds: zero().toInt()),
        hintBuilder: a,
      );
      const second = MapGestures.cooperative(
        touchHint: 'a',
        hintDuration: Duration.zero,
      );
      expect(first, second);
      expect(first.hashCode, second.hashCode);
      expect(second, isNot(const MapGestures.cooperative()));
      expect(
        const MapGestures.cooperative(mouseDrag: null),
        isNot(const MapGestures.cooperative()),
      );
      expect(const MapGestures.cooperative(), isNot(const MapGestures()));
      expect(
        MapGestures.cooperative(hintBuilder: b),
        const MapGestures.cooperative(),
      );
      expect(
        const MapGestures.cooperative(touchHint: 'x').toString(),
        allOf(startsWith('MapGestures.cooperative('), contains('touchHint: x')),
      );
    });

    test('each gesture compares by value', () {
      final pairs = <(Object, Object)>[
        (const PinchGesture(), const PinchGesture(rotateDuringZoom: false)),
        (
          const PinchGesture(),
          const PinchGesture(zoomAnchor: GestureAnchor.cameraCenter),
        ),
        (const ScrollWheelGesture(), const ScrollWheelGesture(zoomPerPixel: 1)),
        (
          const TapZoomGesture(zoomLevels: 1),
          const TapZoomGesture(
            zoomLevels: 1,
            anchor: GestureAnchor.cameraCenter,
          ),
        ),
        (const TapDragGesture(), const TapDragGesture(zoomPerPixel: 1)),
        (
          const SecondaryDragGesture(),
          const SecondaryDragGesture(pitchPerPixel: 0),
        ),
        (
          const TwoFingerDragGesture(),
          const TwoFingerDragGesture(pitchPerPixel: 1),
        ),
        (const BoxZoomGesture(), const BoxZoomGesture(duration: Duration.zero)),
        (const KeyboardGesture(), const KeyboardGesture(panPixels: 1)),
      ];
      for (final (a, b) in pairs) {
        expect(a, isNot(b));
        expect(a.toString(), isNot(b.toString()));
      }
      expect(const DragGesture(), const DragGesture());
      expect(const DragGesture().hashCode, const DragGesture().hashCode);
    });
  });

  group('camera feel', () {
    test('defaults to the stretch of mln-rs and none stops hard', () {
      const elasticity = CameraElasticity();
      expect(elasticity.zoom, AxisElasticity.standardZoom);
      expect(elasticity.pan, AxisElasticity.standardPan);
      expect(AxisElasticity.standardPitch.resistance, 0.5);
      expect(AxisElasticity.standardBearing.maxOverscroll, 15);
      expect(const MapOptions().elasticity, elasticity);
      const none = CameraElasticity.none(pan: AxisElasticity.standardPan);
      expect([none.zoom, none.pitch, none.bearing], everyElement(isNull));
      expect(none, isNot(elasticity));
      expect(
        AxisElasticity(maxOverscroll: one()),
        const AxisElasticity(maxOverscroll: 1),
      );
      expect(
        AxisElasticity(maxOverscroll: one()).hashCode,
        const AxisElasticity(maxOverscroll: 1).hashCode,
      );
      expect(elasticity.toString(), contains('maxOverscroll: 120'));
    });

    test('stops only at north by default', () {
      const detents = CameraDetents();
      expect(detents.bearing, AxisDetent.standardBearing);
      expect([detents.zoom, detents.pitch], everyElement(isNull));
      expect(const MapOptions().detents, detents);
      expect(const CameraDetents.none().bearing, isNull);
      expect(AxisDetent(spacing: one()), const AxisDetent(spacing: 1));
      expect(
        const AxisDetent(spacing: 1),
        isNot(const AxisDetent(spacing: 1, snapDuration: Duration.zero)),
      );
      expect(detents.toString(), contains('snapTolerance: 7.0'));
    });

    test('notches north by default and compares lists by value', () {
      const notches = CameraNotches();
      expect(notches.bearing, [const AxisNotch(spacing: 360)]);
      expect(notches.zoom, isEmpty);
      expect(const MapOptions().notches, notches);
      expect(const CameraNotches.none().bearing, isEmpty);
      final built = CameraNotches(bearing: [AxisNotch(spacing: one() * 360)]);
      expect(built, notches);
      expect(built.hashCode, notches.hashCode);
      expect(
        const CameraNotches(zoom: [AxisNotch(spacing: 1, kind: 2)]),
        isNot(notches),
      );
      expect(notches.toString(), contains('kind: 0'));
    });

    test('takes part in the equality of MapOptions', () {
      expect(
        const MapOptions(elasticity: CameraElasticity.none()),
        isNot(const MapOptions()),
      );
      expect(
        const MapOptions(detents: CameraDetents.none()),
        isNot(const MapOptions()),
      );
      expect(
        const MapOptions(notches: CameraNotches.none()),
        isNot(const MapOptions()),
      );
      expect(
        const MapOptions(notches: CameraNotches.none()).hashCode,
        const MapOptions(notches: CameraNotches.none()).hashCode,
      );
    });

    test('a notch event describes itself', () {
      const event = MapEventCameraNotch(
        axis: CameraAxis.zoom,
        value: 3,
        kind: 1,
        momentum: true,
      );
      expect(event.toString(), contains('CameraAxis.zoom'));
      expect(event.toString(), contains('momentum: true'));
    });
  });

  group('CameraMomentum', () {
    test('defaults to the standard glide and none turns it off', () {
      const momentum = CameraMomentum();
      expect(momentum.pan, AxisMomentum.standardPan);
      expect(momentum.zoom, AxisMomentum.standardZoom);
      expect(momentum.bearing, AxisMomentum.standardBearing);
      expect(momentum.pitch, AxisMomentum.standardPitch);
      expect(const MapOptions().momentum, momentum);
      const none = CameraMomentum.none();
      for (final axis in [none.pan, none.zoom, none.bearing, none.pitch]) {
        expect(axis, const AxisMomentum.none());
      }
      expect(none, isNot(momentum));
      expect(const MapOptions(momentum: none), isNot(const MapOptions()));
    });

    test('compares by value', () {
      const friction = AxisMomentum.friction(
        stopSpeed: 2,
        halfLife: Duration(milliseconds: 300),
        maxDistance: 100,
      );
      expect(
        friction,
        const AxisMomentumFriction(
          stopSpeed: 2,
          halfLife: Duration(milliseconds: 300),
          maxDistance: 100,
        ),
      );
      expect(friction, isNot(const AxisMomentum.friction(stopSpeed: 2)));
      const curve = AxisMomentum.curve(
        referenceSpeed: 1000,
        duration: Duration(milliseconds: 500),
        durationExponent: 0.5,
      );
      expect((curve as AxisMomentumCurve).easing, Curves.easeOutCubic);
      expect(
        curve.hashCode,
        const AxisMomentumCurve(
          referenceSpeed: 1000,
          duration: Duration(milliseconds: 500),
          durationExponent: 0.5,
        ).hashCode,
      );
      expect(
        curve,
        isNot(
          const AxisMomentum.curve(
            referenceSpeed: 1000,
            duration: Duration(milliseconds: 500),
            durationExponent: 0.5,
            easing: Curves.easeOutQuad,
          ),
        ),
      );
      final momentum = const CameraMomentum().copyWith(pan: friction);
      expect(momentum, const CameraMomentum(pan: friction));
      expect(momentum.hashCode, const CameraMomentum(pan: friction).hashCode);
      expect(momentum.toString(), contains('stopSpeed: 2.0'));
      expect(curve.toString(), contains('referenceSpeed: 1000.0'));
      expect(const AxisMomentum.none().toString(), 'AxisMomentum.none()');
    });
  });

  group('restrictedBy', () {
    test('allows what both movements allow', () {
      expect(
        const MapMovements(rotate: false)
            .restrictedBy(const MapMovements(pitch: false)),
        const MapMovements(rotate: false, pitch: false),
      );
    });

    test('allows what both gestures allow and keeps its own options', () {
      expect(
        const MapGestures(
          drag: null,
          pinch: PinchGesture(rotateThreshold: 3),
        ).restrictedBy(
          const MapGestures(
            doubleTap: null,
            pinch: PinchGesture(rotateThreshold: 40),
          ),
        ),
        const MapGestures(
          drag: null,
          doubleTap: null,
          pinch: PinchGesture(rotateThreshold: 3),
        ),
      );
    });

    test('keeps its own mode and only turns gestures off', () {
      const cooperative = MapGestures.cooperative(touchHint: 'a');
      expect(
        cooperative.restrictedBy(
          const MapGestures(drag: null, doubleTap: null),
        ),
        const MapGestures.cooperative(
          mouseDrag: null,
          doubleTap: null,
          touchHint: 'a',
        ),
      );
      expect(
        const MapGestures(pinch: null).restrictedBy(cooperative),
        const MapGestures(pinch: null),
      );
      expect(
        const MapGestures().restrictedBy(
          const MapGestures.cooperative(mouseDrag: null),
        ),
        const MapGestures(drag: null),
      );
    });
  });

  group('MapMovements', () {
    test('allows every movement by default and none with none', () {
      const all = MapMovements();
      const none = MapMovements.none();
      expect([all.pan, all.zoom, all.rotate, all.pitch], everyElement(isTrue));
      expect([
        none.pan,
        none.zoom,
        none.rotate,
        none.pitch,
      ], everyElement(isFalse));
      expect(
        const MapMovements.none(zoom: true),
        const MapMovements(pan: false, rotate: false, pitch: false),
      );
    });

    test('compares by value', () {
      const a = MapMovements(pitch: false);
      final b = const MapMovements().copyWith(pitch: false);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const MapMovements()));
      expect(a.toString(), contains('pitch: false'));
    });
  });

  group('offline models', () {
    const bounds = GeoBox(west: 1, east: 3, south: -3, north: 3);
    const definition = OfflineTilePyramidRegionDefinition(
      bounds: bounds,
      minZoom: 2,
      maxZoom: 4,
      pixelRatio: 1,
      styleUrl: 'https://example.com/style.json',
    );
    const region = OfflineRegion(id: 23, definition: definition);

    test('OfflineRegion compares by value', () {
      const same = OfflineRegion(
        id: 23,
        definition: OfflineTilePyramidRegionDefinition(
          bounds: bounds,
          minZoom: 2,
          maxZoom: 4,
          pixelRatio: 1,
          styleUrl: 'https://example.com/style.json',
        ),
      );
      expect(region, same);
      expect(region.hashCode, same.hashCode);
      expect(
        region,
        isNot(const OfflineRegion(id: 24, definition: definition)),
      );
      expect(region.toString(), contains('styleUrl: ${definition.styleUrl}'));
      expect(definition.includeIdeographs, isFalse);
    });

    test('a geometry definition has the bounds of its geometry', () {
      OfflineGeometryRegionDefinition route() =>
          OfflineGeometryRegionDefinition(
            geometry: LineString.from(const [
              Geographic(lon: 1, lat: 3),
              Geographic(lon: 3, lat: -3),
              Geographic(lon: 2, lat: 0),
            ]),
            minZoom: 2,
            maxZoom: double.infinity,
            pixelRatio: 1,
            styleUrl: 'https://example.com/style.json',
          );
      expect(route().bounds, bounds);
      // Geometries with the same coordinates are equal.
      expect(route(), route());
      expect(route().hashCode, route().hashCode);
      expect(
        route(),
        isNot(
          OfflineGeometryRegionDefinition(
            geometry: LineString.from(const [
              Geographic(lon: 1, lat: 3),
              Geographic(lon: 3, lat: -3),
            ]),
            minZoom: 2,
            maxZoom: double.infinity,
            pixelRatio: 1,
            styleUrl: 'https://example.com/style.json',
          ),
        ),
      );
      expect(route().toString(), contains('"type":"LineString"'));
    });

    test('DownloadProgress reports its progress', () {
      DownloadProgress progress({
        int completed = 1,
        int required = 4,
        bool precise = true,
        bool complete = false,
      }) => DownloadProgress(
        region: region,
        status: OfflineRegionStatus(
          downloadState: OfflineRegionDownloadState.active,
          completedResourceCount: completed,
          completedResourceSize: 100,
          completedTileCount: completed,
          completedTileSize: 80,
          requiredResourceCount: required,
          requiredTileCount: required,
          requiredResourceCountIsPrecise: precise,
          complete: complete,
        ),
      );
      expect(progress().progress, 0.25);
      expect(progress().downloadCompleted, isFalse);
      expect(progress(completed: 0, required: 0).progress, 1);
      expect(progress(precise: false).progress, isNull);
      expect(progress(precise: false, complete: true).progress, 1);
      expect(progress(complete: true).downloadCompleted, isTrue);
      expect(progress(), progress());
      expect(progress().hashCode, progress().hashCode);
      expect(progress(), isNot(progress(completed: 2)));
      expect(progress().toString(), contains('completedTileCount: 1'));
      expect(progress().toString(), contains('downloadState: active'));
    });

    test('download exceptions describe the problem', () {
      const resource = OfflineResourceException(
        regionId: 3,
        reason: OfflineResourceErrorReason.notFound,
        details: 'HTTP 404',
      );
      expect(
        resource.toString(),
        'OfflineDownloadException: A resource of offline region 3 failed to '
        'load (notFound): HTTP 404',
      );
    });
  });

  group('ColorExtension.toHexString', () {
    test('writes RGB with a hash sign', () {
      expect(const Color(0xFF12AB34).toHexString(), '#12AB34');
    });

    test('can leave out the hash sign and add the alpha', () {
      expect(
        const Color(0x8012AB34).toHexString(hashSign: false, alpha: true),
        '8012AB34',
      );
    });
  });

  group('MapEvent', () {
    const point = Geographic(lon: 1, lat: 2);
    const screenPoint = Offset(3, 4);

    test('user input events carry their location', () {
      final events = <MapEventUserInput>[
        const MapEventClick(point: point, screenPoint: screenPoint),
        MapEventDoubleClick(point: point, screenPoint: screenPoint),
        const MapEventSecondaryClick(point: point, screenPoint: screenPoint),
        const MapEventLongClick(point: point, screenPoint: screenPoint),
      ];
      for (final event in events) {
        expect(event.point, point);
        expect(event.screenPoint, screenPoint);
        expect(event.toString(), startsWith('${event.runtimeType}('));
        expect(event.toString(), contains('screenPoint: $screenPoint'));
      }
    });

    test('camera events carry the camera and the reason', () {
      const camera = CameraPosition(
        center: point,
        zoom: 1,
        bearing: 0,
        pitch: 0,
      );
      const move = MapEventCameraMove(
        camera: camera,
        reason: CameraChangeReason.gesture,
      );
      expect(move.camera, camera);
      expect(move.reason, CameraChangeReason.gesture);
      const end = MapEventCameraMoveEnd(
        camera: camera,
        reason: CameraChangeReason.programmatic,
      );
      expect(end.camera, camera);
      expect(end.reason, CameraChangeReason.programmatic);
      expect(
        const MapEventCameraMoveStart(reason: CameraChangeReason.map).reason,
        CameraChangeReason.map,
      );
    });
  });

  group('QueryGeometry', () {
    test('compares by value', () {
      expect(
        const QueryGeometry.point(Offset(1, 2)),
        const QueryGeometry.point(Offset(1, 2)),
      );
      expect(
        const QueryGeometry.point(Offset(1, 2)),
        isNot(const QueryGeometry.point(Offset(2, 1))),
      );
      const rect = Rect.fromLTWH(0, 0, 10, 10);
      expect(const QueryGeometry.rect(rect), const QueryGeometry.rect(rect));
      expect(
        const QueryGeometry.rect(rect).hashCode,
        const QueryGeometry.rect(rect).hashCode,
      );
      const line = [Offset(1, 2), Offset(3, 4)];
      expect(QueryGeometry.line(line), QueryGeometry.line(List.of(line)));
      expect(
        QueryGeometry.line(line).hashCode,
        QueryGeometry.line(List.of(line)).hashCode,
      );
      expect(
        QueryGeometry.line(line),
        isNot(QueryGeometry.line(const [Offset(1, 2), Offset(3, 5)])),
      );
      expect(
        () => QueryGeometry.line(const [Offset(1, 2)]),
        throwsArgumentError,
      );
      final points = List.of(line);
      final geometry = QueryGeometry.line(points) as QueryGeometryLine;
      points.add(Offset.zero);
      expect(geometry.points, line);
      expect(const QueryGeometry.viewport(), const QueryGeometry.viewport());
      expect(
        const QueryGeometry.viewport(),
        isNot(const QueryGeometry.rect(rect)),
      );
    });
  });

  group('SourceFeature', () {
    test('compares id, source layer and properties', () {
      const feature = SourceFeature(id: 1, properties: {'a': 1});
      expect(feature, const SourceFeature(id: 1, properties: {'a': 1}));
      expect(
        feature.hashCode,
        const SourceFeature(id: 1, properties: {'a': 1}).hashCode,
      );
      expect(feature, isNot(const SourceFeature(id: 2, properties: {'a': 1})));
      expect(feature, isNot(const SourceFeature(id: 1, properties: {'a': 2})));
      expect(
        feature,
        isNot(
          const SourceFeature(id: 1, properties: {'a': 1}, sourceLayer: 'l'),
        ),
      );
    });
  });

  group('GeoJsonData', () {
    const point = Point(Geographic(lon: 1, lat: 2));
    const json = {
      'type': 'Point',
      'coordinates': [1.0, 2.0],
    };

    test('gives every kind as text and as JSON', () {
      for (final data in [
        const GeoJsonData.geometry(point),
        const GeoJsonData.json(json),
        GeoJsonData.text(point.toText()),
      ]) {
        expect(data.toJson(), json, reason: '$data');
        expect(jsonDecode(data.toText()), json, reason: '$data');
      }
      const feature = GeoJsonData.feature(Feature(geometry: point, id: 1));
      expect(feature.toJson()['type'], 'Feature');
      final collection = GeoJsonData.featureCollection(
        FeatureCollection(const [Feature(geometry: point)]),
      );
      expect(collection.toJson()['features'], hasLength(1));
    });

    test('compares by kind and value', () {
      expect(GeoJsonData.json(Map.of(json)), GeoJsonData.json(Map.of(json)));
      expect(
        GeoJsonData.json(Map.of(json)).hashCode,
        GeoJsonData.json(Map.of(json)).hashCode,
      );
      expect(GeoJsonData.text('{}' * 1), GeoJsonData.text('{}' * 1));
      expect(const GeoJsonData.text('{}'), isNot(const GeoJsonData.json({})));
    });
  });

  group('GeoJsonSource', () {
    test('reads back its JSON, with clustering', () {
      final source = GeoJsonSourceData(
        id: 'g',
        data: const .json({'type': 'FeatureCollection', 'features': []}),
        maxZoom: 14,
        attribution: 'A',
        buffer: 64,
        tolerance: 1,
        lineMetrics: true,
        cluster: GeoJsonCluster(
          radius: 40,
          maxZoom: 12,
          minPoints: 3,
          properties: {
            'sum': ClusterProperty(
              reduce: .sum([
                Expression.accumulated().asNumber(),
                Expression.get('sum').asNumber(),
              ]),
              map: .get('mag'),
            ),
          },
        ),
      );
      final json = source.toJson();
      expect(json['clusterProperties'], {
        'sum': [
          [
            '+',
            [
              'number',
              ['accumulated'],
            ],
            [
              'number',
              ['get', 'sum'],
            ],
          ],
          ['get', 'mag'],
        ],
      });
      final read = Source.fromJson('g', json) as GeoJsonSourceData;
      expect(read.toJson(), json);
      expect(read.cluster, source.cluster);
      expect(read.data, source.data);
    });

    test('reads back constant cluster expressions as they were', () {
      final json = {
        'type': 'geojson',
        'data': 'https://g',
        'cluster': true,
        'clusterProperties': {
          'color': [
            ['accumulated'],
            ['rgb', 255, 0, 0],
          ],
        },
      };
      final read = Source.fromJson('g', json) as GeoJsonSource;
      expect(read.toJson()['clusterProperties'], json['clusterProperties']);
    });

    test('has no cluster options without clustering', () {
      const source = GeoJsonSource.url(id: 'g', url: 'https://g');
      expect(source.toJson().keys, isNot(contains('cluster')));
      expect(
        (Source.fromJson('g', {
          'type': 'geojson',
          'data': 'https://g',
          'clusterRadius': 10,
        }) as GeoJsonSource).cluster,
        isNull,
      );
    });

    test('reads no promoteId of the object form', () {
      final read = Source.fromJson('g', {
        'type': 'geojson',
        'data': 'https://g',
        'promoteId': {'layer': 'name'},
      }) as GeoJsonSource;
      expect(read.promoteId, isNull);
    });

    test('reads back the filter and the ids, but not the tiling', () {
      final source = GeoJsonSource.url(
        id: 'g',
        url: 'https://g',
        filter: .equal(.get('kind'), const .literal('a')),
        generateId: true,
        promoteId: 'name',
        synchronousTiling: true,
      );
      final json = source.toJson();
      expect(json['filter'], [
        '==',
        ['get', 'kind'],
        'a',
      ]);
      expect(json['generateId'], isTrue);
      expect(json['promoteId'], 'name');
      expect(json.keys, isNot(contains('synchronousTiling')));
      final read = Source.fromJson('g', json) as GeoJsonSource;
      expect(read.toJson(), json);
      expect(read.promoteId, 'name');
      expect(read.generateId, isTrue);
      expect(read.synchronousTiling, isFalse);
      expect(
        const GeoJsonSource.url(id: 'g', url: 'https://g').toJson().keys,
        isNot(anyOf(contains('filter'), contains('generateId'))),
      );
    });
  });

  group('MapProjection', () {
    test('serializes to the projection definitions of the spec', () {
      expect(
        const Expression<MapProjection>.literal(.verticalPerspective).toJson(),
        'vertical-perspective',
      );
      expect(
        Expression.interpolate<MapProjection>(const .linear(), .zoom(), {
          10: const .literal(.globe),
          12: const .literal(.mercator),
        }).toJson(),
        [
          'interpolate',
          ['linear'],
          ['zoom'],
          10,
          'globe',
          12,
          'mercator',
        ],
      );
    });
  });

  group('StyleImageOptions', () {
    const options = StyleImageOptions(
      sdf: true,
      stretchX: [(1, 2)],
      stretchY: [(3, 4)],
      content: Rect.fromLTRB(1, 2, 3, 4),
      textFitWidth: .stretchOnly,
      textFitHeight: .proportional,
    );

    test('scales its positions', () {
      expect(options.scaled(1), same(options));
      expect(
        options.scaled(2),
        const StyleImageOptions(
          sdf: true,
          stretchX: [(2, 4)],
          stretchY: [(6, 8)],
          content: Rect.fromLTRB(2, 4, 6, 8),
          textFitWidth: .stretchOnly,
          textFitHeight: .proportional,
        ),
      );
    });

    test('compares by value', () {
      expect(options.scaled(2), options.scaled(2));
      expect(options.scaled(2).hashCode, options.scaled(2).hashCode);
      expect(options, isNot(const StyleImageOptions()));
    });
  });
  group('StyleTerrain', () {
    StyleTerrain terrain(double exaggeration) =>
        StyleTerrain(sourceId: 'dem', exaggeration: exaggeration);

    test('encodes the terrain of the style spec', () {
      expect(const StyleTerrain(sourceId: 'dem').toJson(), {
        'source': 'dem',
        'exaggeration': 1,
      });
      expect(terrain(2).toJson(), {'source': 'dem', 'exaggeration': 2});
    });

    test('compares by value', () {
      expect(terrain(2), terrain(2));
      expect(terrain(2).hashCode, terrain(2).hashCode);
      expect(terrain(2), isNot(terrain(3)));
      expect(terrain(2), isNot(const StyleTerrain(sourceId: 'other')));
    });
  });

  test('OfflineRegionExpiry compares by value', () {
    OfflineRegionExpiry expiry(int stale) => OfflineRegionExpiry(
      staleAfter: DateTime.utc(2026),
      usableOfflineUntil: null,
      staleResourceCount: stale,
      unusableResourceCount: 0,
    );
    expect(expiry(1), expiry(1));
    expect(expiry(1).hashCode, expiry(1).hashCode);
    expect(expiry(1), isNot(expiry(2)));
    expect(expiry(1).toString(), contains('staleResourceCount: 1'));
  });
}

/// Zero, from a call and not a constant.
double zero() => 0;

/// One, from a call and not a constant.
double one() => 1;
