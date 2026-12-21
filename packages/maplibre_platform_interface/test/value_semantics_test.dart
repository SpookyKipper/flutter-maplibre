// The values under test must be separate instances, which const would
// canonicalize into one.
// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables

import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Checks the value contract of [value]: it equals [same], a separately made
/// equal value, with the same hash code, and differs from each of
/// [different]. Unless [describes] is false, its toString names its kind
/// and differs from the one of each different value of the same type.
void _expectValue(
  Object value,
  Object same,
  List<Object> different, {
  bool describes = true,
}) {
  expect(identical(value, same), isFalse, reason: 'needs a separate value');
  expect(value, same);
  expect(same, value);
  expect(value.hashCode, same.hashCode, reason: '$value');
  for (final other in different) {
    expect(value, isNot(other));
    expect(other, isNot(value));
  }
  if (!describes) return;
  expect(value.toString(), isNot(startsWith('Instance of')));
  expect(value.toString(), same.toString());
  for (final other in different) {
    if (other.runtimeType != value.runtimeType) continue;
    expect(value.toString(), isNot(other.toString()), reason: '$other');
  }
}

void main() {
  const lonLat = Geographic(lon: 1, lat: 2);
  const otherLonLat = Geographic(lon: 3, lat: 4);

  group('MapStyle', () {
    test('every kind is a value that names its source', () {
      _expectValue(MapStyle.url('a'), MapStyle.url('a'), [
        MapStyle.url('b'),
        MapStyle.asset('a'),
      ]);
      _expectValue(MapStyle.json('{}'), MapStyle.json('{}'), [
        MapStyle.json('{"version":8}'),
      ]);
      _expectValue(MapStyle.asset('a.json'), MapStyle.asset('a.json'), [
        MapStyle.asset('b.json'),
        MapStyle.file('a.json'),
      ]);
      _expectValue(MapStyle.file('/a.json'), MapStyle.file('/a.json'), [
        MapStyle.file('/b.json'),
      ]);
    });

    test('a JSON style is described by its length, not its text', () {
      expect(MapStyle.json('{"version":8}').toString(), contains('13'));
      expect(MapStyle.json('{"version":8}').toString(), isNot(contains('8}')));
    });
  });

  group('QueryGeometry', () {
    test('every kind is a value that names its shape', () {
      _expectValue(
        QueryGeometry.point(const Offset(1, 2)),
        QueryGeometry.point(const Offset(1, 2)),
        [QueryGeometry.point(const Offset(2, 1))],
      );
      _expectValue(
        QueryGeometry.rect(const Rect.fromLTWH(0, 0, 1, 1)),
        QueryGeometry.rect(const Rect.fromLTWH(0, 0, 1, 1)),
        [QueryGeometry.rect(const Rect.fromLTWH(0, 0, 2, 1))],
      );
      _expectValue(
        QueryGeometry.line(const [Offset.zero, Offset(1, 1)]),
        QueryGeometry.line(const [Offset.zero, Offset(1, 1)]),
        [
          QueryGeometry.line(const [Offset.zero, Offset(1, 2)]),
          QueryGeometry.line(const [Offset.zero, Offset(1, 1), Offset(2, 2)]),
        ],
      );
      _expectValue(QueryGeometry.viewport(), QueryGeometry.viewport(), [
        QueryGeometry.point(Offset.zero),
      ]);
    });
  });

  group('VisibleRegion', () {
    VisibleRegion region({Geographic nearRight = lonLat}) => VisibleRegion(
      farLeft: const Geographic(lon: -1, lat: 1),
      farRight: const Geographic(lon: 1, lat: 1),
      nearLeft: const Geographic(lon: -1, lat: -1),
      nearRight: nearRight,
    );

    test('is a value', () {
      _expectValue(region(), region(), [region(nearRight: otherLonLat)]);
    });
  });

  group('CameraAnimation', () {
    test('an ease is a value of its duration and curve', () {
      _expectValue(
        CameraAnimation.ease(duration: const Duration(seconds: 1)),
        CameraAnimation.ease(duration: const Duration(seconds: 1)),
        [
          CameraAnimation.ease(duration: const Duration(seconds: 2)),
          CameraAnimation.ease(
            duration: const Duration(seconds: 1),
            curve: Curves.easeIn,
          ),
          CameraAnimation.fly(duration: const Duration(seconds: 1)),
        ],
      );
    });

    test('curves compare by their control points', () {
      // Cubic compares by identity, so these curves are not const.
      Cubic curve(double b) => Cubic(0.25, b, 0.25, 1);
      _expectValue(
        CameraAnimation.ease(curve: curve(0.1)),
        CameraAnimation.ease(curve: curve(0.1)),
        [CameraAnimation.ease(curve: curve(0.2))],
      );
      _expectValue(
        CameraAnimation.fly(curve: curve(0.1)),
        CameraAnimation.fly(curve: curve(0.1)),
        [CameraAnimation.fly(curve: curve(0.2))],
      );
    });

    test('a flight is a value of its duration, speed, peak and curve', () {
      CameraAnimation fly({
        Duration? duration,
        double speed = 1.2,
        double? peakZoom,
        Cubic curve = Curves.ease,
      }) => CameraAnimation.fly(
        duration: duration,
        speed: speed,
        peakZoom: peakZoom,
        curve: curve,
      );
      _expectValue(fly(peakZoom: 3), fly(peakZoom: 3), [
        fly(),
        fly(peakZoom: 4),
        fly(peakZoom: 3, speed: 2),
        fly(peakZoom: 3, duration: const Duration(seconds: 1)),
        fly(peakZoom: 3, curve: Curves.easeIn),
      ]);
    });
  });

  group('CameraPosition', () {
    test('differs in each of its values', () {
      CameraPosition camera({
        Geographic center = lonLat,
        double zoom = 1,
        double bearing = 0,
        double pitch = 0,
        double roll = 0,
        Alignment focus = Alignment.center,
        double fieldOfView = 36.87,
        double centerAltitude = 0,
      }) => CameraPosition(
        center: center,
        zoom: zoom,
        bearing: bearing,
        pitch: pitch,
        roll: roll,
        focus: focus,
        fieldOfView: fieldOfView,
        centerAltitude: centerAltitude,
      );
      _expectValue(camera(), camera(), [
        camera(center: otherLonLat),
        camera(zoom: 2),
        camera(bearing: 10),
        camera(pitch: 10),
        camera(roll: 10),
        camera(focus: Alignment.topCenter),
        camera(fieldOfView: 60),
        camera(centerAltitude: 100),
      ]);
    });
  });

  group('CameraUpdate', () {
    test('a position differs in each of its values', () {
      CameraUpdate position({
        Geographic? center,
        double? zoom,
        double? bearing,
        double? pitch,
        double? roll,
        Alignment? focus,
        Offset? anchor,
        double? fieldOfView,
        double? centerAltitude,
      }) => CameraUpdate.position(
        center: center,
        zoom: zoom,
        bearing: bearing,
        pitch: pitch,
        roll: roll,
        focus: focus,
        anchor: anchor,
        fieldOfView: fieldOfView,
        centerAltitude: centerAltitude,
      );
      _expectValue(position(zoom: 1), position(zoom: 1), [
        position(),
        position(zoom: 1, center: lonLat),
        position(zoom: 1, bearing: 1),
        position(zoom: 1, pitch: 1),
        position(zoom: 1, roll: 1),
        position(zoom: 1, focus: Alignment.topLeft),
        position(zoom: 1, anchor: Offset.zero),
        position(zoom: 1, fieldOfView: 50),
        position(zoom: 1, centerAltitude: 10),
      ]);
    });

    test('lookAt is a value of its target and position', () {
      _expectValue(
        CameraUpdate.lookAt(lonLat, from: otherLonLat),
        CameraUpdate.lookAt(lonLat, from: otherLonLat),
        [
          CameraUpdate.lookAt(otherLonLat, from: lonLat),
          CameraUpdate.lookAt(lonLat, from: lonLat),
        ],
      );
    });

    test('fits differ in each of their options', () {
      const box = GeoBox(west: 0, south: 0, east: 1, north: 1);
      CameraUpdate bounds({
        GeoBox bounds = box,
        EdgeInsets margin = EdgeInsets.zero,
        Alignment? focus,
        Geographic? center,
        double? bearing,
        double? pitch,
        double? maxZoom,
      }) => CameraUpdate.bounds(
        bounds,
        margin: margin,
        focus: focus,
        center: center,
        bearing: bearing,
        pitch: pitch,
        maxZoom: maxZoom,
      );
      _expectValue(bounds(), bounds(), [
        bounds(bounds: const GeoBox(west: 0, south: 0, east: 2, north: 1)),
        bounds(margin: const EdgeInsets.all(1)),
        bounds(focus: Alignment.topLeft),
        bounds(center: lonLat),
        bounds(bearing: 1),
        bounds(pitch: 1),
        bounds(maxZoom: 10),
      ]);
    });

    test('points are a value of their list and fit', () {
      _expectValue(
        CameraUpdate.points([lonLat, otherLonLat], maxZoom: 3),
        CameraUpdate.points([lonLat, otherLonLat], maxZoom: 3),
        [
          CameraUpdate.points([lonLat, otherLonLat]),
          CameraUpdate.points([otherLonLat, lonLat], maxZoom: 3),
          CameraUpdate.points([lonLat], maxZoom: 3),
        ],
      );
    });

    test('a geometry is a value of its geometry and fit', () {
      final line = LineString.from(const [lonLat, otherLonLat]);
      _expectValue(
        CameraUpdate.geometry(line, pitch: 10),
        CameraUpdate.geometry(line, pitch: 10),
        [
          CameraUpdate.geometry(line),
          CameraUpdate.geometry(
            LineString.from(const [lonLat, Geographic(lon: 5, lat: 6)]),
            pitch: 10,
          ),
        ],
      );
      expect(
        CameraUpdate.geometry(line, pitch: 10).toString(),
        contains(line.toText()),
      );
    });

    test('a fit of nothing has no bounds', () {
      final empty = LineString.from(const <Geographic>[]);
      expect(
        () => (CameraUpdate.geometry(empty) as CameraUpdateFit).bounds,
        throwsArgumentError,
      );
      expect(
        () => (const CameraUpdate.points([]) as CameraUpdateFit).bounds,
        throwsArgumentError,
      );
    });
  });

  group('LayerAnchor', () {
    test('every kind is a value that names its place', () {
      _expectValue(LayerAnchor.top(), LayerAnchor.top(), [
        LayerAnchor.bottom(),
        LayerAnchor.above('a'),
      ]);
      _expectValue(LayerAnchor.bottom(), LayerAnchor.bottom(), [
        LayerAnchor.top(),
        LayerAnchor.below('a'),
      ]);
      _expectValue(LayerAnchor.below('a'), LayerAnchor.below('a'), [
        LayerAnchor.below('b'),
        LayerAnchor.above('a'),
      ]);
      _expectValue(LayerAnchor.above('a'), LayerAnchor.above('a'), [
        LayerAnchor.above('b'),
        LayerAnchor.below('a'),
      ]);
    });

    test('the kinds hash apart from each other', () {
      expect(
        const LayerAnchor.below('a').hashCode,
        isNot(const LayerAnchor.above('a').hashCode),
      );
    });

    test('anchors with a test are equal by their test', () {
      _expectValue(
        LayerAnchor.belowWhere(_isFill),
        LayerAnchor.belowWhere(_isFill),
        [
          LayerAnchor.aboveWhere(_isFill),
          LayerAnchor.belowWhere(_isLine),
          LayerAnchor.belowLabels(),
        ],
      );
      _expectValue(
        LayerAnchor.aboveWhere(_isFill),
        LayerAnchor.aboveWhere(_isFill),
        [LayerAnchor.belowWhere(_isFill), LayerAnchor.aboveWhere(_isLine)],
      );
      _expectValue(LayerAnchor.belowLabels(), LayerAnchor.belowLabels(), [
        LayerAnchor.belowWhere(_isFill),
        LayerAnchor.top(),
      ]);
      expect(
        const LayerAnchor.belowLabels().toString(),
        'LayerAnchor.belowLabels()',
      );
    });
  });

  group('MarkerIcon', () {
    test('every kind is a value of what it shows', () {
      const icon = IconData(0xe55f);
      _expectValue(
        MarkerIcon.iconData(icon, size: 24),
        MarkerIcon.iconData(icon, size: 24),
        [
          MarkerIcon.iconData(icon),
          MarkerIcon.iconData(const IconData(0xe153), size: 24),
          MarkerIcon.iconData(icon, size: 24, color: const Color(0xFFFF0000)),
        ],
        describes: false,
      );
      _expectValue(
        MarkerIcon.asset('a.png', pixelRatio: 2),
        MarkerIcon.asset('a.png', pixelRatio: 2),
        [MarkerIcon.asset('a.png'), MarkerIcon.asset('b.png', pixelRatio: 2)],
        describes: false,
      );
      const provider = AssetImage('a.png');
      _expectValue(
        MarkerIcon.provider(provider),
        MarkerIcon.provider(provider),
        [MarkerIcon.provider(const AssetImage('b.png'))],
        describes: false,
      );
      _expectValue(MarkerIcon.named('pin'), MarkerIcon.named('pin'), [
        MarkerIcon.named('flag'),
        MarkerIcon.asset('pin'),
      ], describes: false);
      _expectValue(
        MarkerIcon.expression(Expression.get('icon').asString()),
        MarkerIcon.expression(Expression.get('icon').asString()),
        [
          MarkerIcon.expression(Expression.get('other').asString()),
          MarkerIcon.named('icon'),
        ],
        describes: false,
      );
    });

    test('bytes compare by content and hash their ends', () {
      Uint8List bytes(int length, {int last = 0}) =>
          Uint8List(length)..[length - 1] = last;
      _expectValue(
        MarkerIcon.bytes(bytes(100), pixelRatio: 2),
        MarkerIcon.bytes(bytes(100), pixelRatio: 2),
        [
          MarkerIcon.bytes(bytes(100)),
          MarkerIcon.bytes(bytes(100, last: 1), pixelRatio: 2),
          MarkerIcon.bytes(bytes(101), pixelRatio: 2),
        ],
        describes: false,
      );
      // Short lists hash every byte.
      _expectValue(
        MarkerIcon.bytes(bytes(3, last: 7)),
        MarkerIcon.bytes(bytes(3, last: 7)),
        [MarkerIcon.bytes(bytes(3, last: 8))],
        describes: false,
      );
      final shared = bytes(10);
      expect(MarkerIcon.bytes(shared), MarkerIcon.bytes(shared));
    });
  });

  group('AxisMomentum', () {
    test('a friction glide differs in each of its values', () {
      AxisMomentum friction({
        double stopSpeed = 1,
        Duration halfLife = const Duration(milliseconds: 140),
        double minSpeed = 0,
        double maxSpeed = double.infinity,
        double maxDistance = double.infinity,
      }) => AxisMomentum.friction(
        stopSpeed: stopSpeed,
        halfLife: halfLife,
        minSpeed: minSpeed,
        maxSpeed: maxSpeed,
        maxDistance: maxDistance,
      );
      _expectValue(friction(), friction(), [
        friction(stopSpeed: 2),
        friction(halfLife: const Duration(milliseconds: 200)),
        friction(minSpeed: 1),
        friction(maxSpeed: 100),
        friction(maxDistance: 100),
      ]);
    });

    test('a curve glide differs in each of its values', () {
      AxisMomentum curve({
        double referenceSpeed = 1,
        Duration duration = const Duration(seconds: 1),
        double durationExponent = 0,
        Cubic easing = Curves.easeOutCubic,
        double minSpeed = 0,
        double maxSpeed = double.infinity,
        double maxDistance = double.infinity,
      }) => AxisMomentum.curve(
        referenceSpeed: referenceSpeed,
        duration: duration,
        durationExponent: durationExponent,
        easing: easing,
        minSpeed: minSpeed,
        maxSpeed: maxSpeed,
        maxDistance: maxDistance,
      );
      _expectValue(curve(), curve(), [
        curve(referenceSpeed: 2),
        curve(duration: const Duration(seconds: 2)),
        curve(durationExponent: 0.5),
        curve(easing: Curves.easeOut),
        curve(minSpeed: 1),
        curve(maxSpeed: 100),
        curve(maxDistance: 100),
      ]);
      // Curves compare by their control points, not by identity.
      expect(
        curve(easing: const Cubic(0.1, 0.2, 0.3, 0.4)),
        curve(easing: const Cubic(0.1, 0.2, 0.3, 0.4)),
      );
    });

    test('no glide is a value of its own', () {
      _expectValue(AxisMomentum.none(), AxisMomentum.none(), [
        AxisMomentum.standardPan,
      ]);
    });

    test('copyWith replaces only the given axes', () {
      const momentum = CameraMomentum();
      const none = AxisMomentum.none();
      final copy = momentum.copyWith(zoom: none);
      expect(copy.zoom, none);
      expect(copy.pan, momentum.pan);
      expect(copy.bearing, momentum.bearing);
      expect(copy.pitch, momentum.pitch);
      expect(momentum.copyWith(), momentum);
      expect(
        momentum.copyWith(pan: none, bearing: none, pitch: none, zoom: none),
        const CameraMomentum.none(),
      );
    });
  });

  group('GeoJsonData', () {
    const point = Point(lonLat);
    test('every kind is a value of its data', () {
      _expectValue(GeoJsonData.geometry(point), GeoJsonData.geometry(point), [
        GeoJsonData.geometry(const Point(otherLonLat)),
        GeoJsonData.feature(const Feature(geometry: point)),
      ], describes: false);
      _expectValue(
        GeoJsonData.feature(const Feature(id: 1, geometry: point)),
        GeoJsonData.feature(const Feature(id: 1, geometry: point)),
        [GeoJsonData.feature(const Feature(id: 2, geometry: point))],
        describes: false,
      );
      final collection = FeatureCollection(const [Feature(geometry: point)]);
      _expectValue(
        GeoJsonData.featureCollection(collection),
        GeoJsonData.featureCollection(collection),
        [GeoJsonData.featureCollection(FeatureCollection(const []))],
        describes: false,
      );
      _expectValue(
        GeoJsonData.text('{"type":"Point"}'),
        GeoJsonData.text('{"type":"Point"}'),
        [GeoJsonData.text('{"type": "Point"}')],
        describes: false,
      );
    });
  });

  group('MapLogMessage', () {
    test('differs in each of its values and names them', () {
      MapLogMessage message({
        MapLogSeverity severity = MapLogSeverity.warning,
        MapLogCategory category = MapLogCategory.httpRequest,
        String message = 'Not found',
        int code = 404,
      }) => MapLogMessage(
        severity: severity,
        category: category,
        message: message,
        code: code,
      );
      _expectValue(message(), message(), [
        message(severity: MapLogSeverity.error),
        message(category: MapLogCategory.general),
        message(message: 'Gone'),
        message(code: 410),
      ]);
      expect(
        message().toString(),
        'MapLogMessage(warning, httpRequest, code: 404, Not found)',
      );
      expect(
        const MapLogMessage(
          severity: MapLogSeverity.info,
          category: MapLogCategory.general,
          message: 'a',
        ).code,
        0,
      );
    });
  });

  group('FeatureRef', () {
    test('is a value that names its source layer only if it has one', () {
      _expectValue(
        const FeatureRef(sourceId: 's', id: 1),
        FeatureRef(sourceId: 's', id: 1),
        [
          const FeatureRef(sourceId: 's', id: 2),
          const FeatureRef(sourceId: 't', id: 1),
          const FeatureRef(sourceId: 's', id: 1, sourceLayer: 'l'),
        ],
      );
      expect(
        const FeatureRef(sourceId: 's', id: 1, sourceLayer: 'l').toString(),
        contains('s/l'),
      );
    });

    test('takes the feature of a query, without an empty source layer', () {
      const rendered = RenderedFeature(
        id: 3,
        properties: {},
        layerId: 'layer',
        sourceId: 'source',
        sourceLayer: '',
      );
      expect(
        FeatureRef.of(rendered),
        const FeatureRef(sourceId: 'source', id: 3),
      );
      expect(
        () => FeatureRef.of(
          const RenderedFeature(id: null, properties: {}, sourceId: 'source'),
        ),
        throwsArgumentError,
      );
      expect(
        () => FeatureRef.of(const RenderedFeature(id: 1, properties: {})),
        throwsArgumentError,
      );
    });
  });

  group('SourceFeature', () {
    test('names its values and its geometry as GeoJSON', () {
      const feature = SourceFeature(
        id: 1,
        properties: {'a': 1},
        geometry: Point(lonLat),
        sourceLayer: 'layer',
      );
      expect(feature.toString(), contains('id: 1'));
      expect(feature.toString(), contains('"type":"Point"'));
      expect(feature.toString(), contains('sourceLayer: layer'));
    });
  });

  group('LayerFeatureEvent', () {
    test('differs in each of its values', () {
      const feature = Feature(geometry: Point(lonLat));
      LayerFeatureEvent event({
        int index = 0,
        Feature feature = feature,
        Geometry geometry = const Point(lonLat),
        Geographic point = lonLat,
        Offset screenPoint = Offset.zero,
      }) => LayerFeatureEvent(
        index: index,
        feature: feature,
        geometry: geometry,
        point: point,
        screenPoint: screenPoint,
      );
      _expectValue(event(), event(), [
        event(index: 1),
        event(feature: const Feature(id: 1, geometry: Point(lonLat))),
        event(geometry: const Point(otherLonLat)),
        event(point: otherLonLat),
        event(screenPoint: const Offset(1, 1)),
      ], describes: false);
      expect(event(index: 2).toString(), contains('index: 2'));
    });
  });

  group('MapEvent', () {
    const camera = CameraPosition(
      center: lonLat,
      zoom: 1,
      bearing: 0,
      pitch: 0,
    );

    test('every event names its kind and values', () {
      final events = <MapEvent, List<String>>{
        const MapEventCameraMoveStart(reason: CameraChangeReason.gesture): [
          'gesture',
        ],
        const MapEventCameraMove(
          camera: camera,
          reason: CameraChangeReason.map,
        ): [
          'zoom: 1',
          'map',
        ],
        const MapEventCameraMoveEnd(
          camera: camera,
          reason: CameraChangeReason.programmatic,
        ): [
          'zoom: 1',
          'programmatic',
        ],
        const MapEventPointerMove(point: lonLat, screenPoint: Offset(5, 6)): [
          'Offset(5.0, 6.0)',
        ],
        const MapEventPointerLeave(): [],
        MapEventDragStart(point: lonLat, screenPoint: const Offset(7, 8)): [
          'Offset(7.0, 8.0)',
        ],
        const MapEventDrag(point: lonLat, screenPoint: Offset(9, 1)): [
          'Offset(9.0, 1.0)',
        ],
        const MapEventDragEnd(point: lonLat, screenPoint: Offset(2, 3)): [
          'Offset(2.0, 3.0)',
        ],
        const MapEventIdle(): [],
        const MapEventError(
          kind: MapErrorKind.source,
          message: 'broken',
          sourceId: 'tiles',
        ): [
          'source',
          'broken',
          'tiles',
        ],
        const MapEventStyleImageMissing(id: 'pin'): ['pin'],
        const MapEventLoadingStarted(): [],
        const MapEventLoadingFinished(): [],
        const MapEventSourceChanged(sourceId: 'points'): ['points'],
        const MapEventCameraNotch(
          axis: CameraAxis.bearing,
          value: 90,
          kind: 2,
          momentum: true,
        ): [
          'bearing',
          '90',
          'kind: 2',
          'momentum: true',
        ],
        const MapEventTile(
          operation: MapTileOperation.endParse,
          sourceId: 'tiles',
          z: 3,
          x: 4,
          y: 5,
          overscaledZ: 6,
        ): [
          'endParse',
          'tiles',
          '3/4/5',
          'overscaledZ: 6',
        ],
        const MapEventRenderFrame(
          fullyRendered: true,
          stats: MapRenderingStats(
            encodingTime: Duration(milliseconds: 1),
            renderingTime: Duration(milliseconds: 2),
            drawCalls: 42,
          ),
        ): [
          'fullyRendered: true',
          'drawCalls: 42',
        ],
        const MapEventRenderMap(fullyRendered: false): ['false'],
        const MapEventGlyphs(
          state: MapResourceState.loaded,
          fontStack: ['Noto Sans'],
          first: 0,
          last: 255,
        ): [
          'loaded',
          'Noto Sans',
          'last: 255',
        ],
        const MapEventSprite(
          state: MapResourceState.requested,
          id: 'default',
          url: 'https://example.com/sprite',
        ): [
          'requested',
          'default',
          'https://example.com/sprite',
        ],
        const MapEventRenderingChanged(paused: true): ['paused: true'],
        const MapEventResize(size: Size(10, 20)): ['Size(10.0, 20.0)'],
      };
      for (final MapEvent(:runtimeType) in events.keys) {
        expect(
          events.keys.where((event) => event.runtimeType == runtimeType),
          hasLength(1),
        );
      }
      events.forEach((event, values) {
        final text = event.toString();
        expect(text, startsWith('${event.runtimeType}('));
        for (final value in values) {
          expect(text, contains(value), reason: text);
        }
      });
    });

    test('a drag start remembers that its default was prevented', () {
      final event = MapEventDragStart(point: lonLat, screenPoint: Offset.zero);
      expect(event.defaultPrevented, isFalse);
      event.preventDefault();
      expect(event.defaultPrevented, isTrue);
    });
  });
}

bool _isFill(StyleLayer layer) => layer is FillStyleLayer;

bool _isLine(StyleLayer layer) => layer is LineStyleLayer;
