import 'dart:async';
import 'dart:convert';
import 'dart:io';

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
  group('Events', () {
    testWidgets('report loading start before loading end', (tester) async {
      final map = await pumpMap(tester);
      final started = await map.waitForEvent<MapEventLoadingStarted>();
      final finished = await map.waitForEvent<MapEventLoadingFinished>();
      expect(
        map.events.indexOf(finished),
        greaterThan(map.events.indexOf(started)),
      );
    });

    testWidgets('report a style that fails to load', (tester) async {
      final map = await pumpMap(tester);
      final since = map.events.length;
      // A browser fails at once on the discard port, where nothing listens.
      // MapLibre Native retries a refused connection, but not a 404.
      var url = 'http://127.0.0.1:9/style.json';
      if (!kIsWeb) {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));
        server.listen((request) {
          request.response.statusCode = HttpStatus.notFound;
          unawaited(request.response.close());
        });
        url = 'http://127.0.0.1:${server.port}/style.json';
      }
      await map.setOptions(MapOptions(style: MapStyle.url(url)));
      final error = await map.waitForEvent<MapEventError>(since: since);
      expect(error.message, isNotEmpty);
    });

    testWidgets('report an image that the style lacks', (tester) async {
      final map = await pumpMap(tester);
      final since = map.events.length;
      await map.style.sources.add(
        const GeoJsonSource.data(
          id: 'points',
          data: .json({
            'type': 'Feature',
            'geometry': {
              'type': 'Point',
              'coordinates': [0, 0],
            },
          }),
        ),
      );
      await map.style.layers.add(
        SymbolStyleLayer(
          id: 'icons',
          sourceId: 'points',
          iconImage: const .literal('missing-icon'),
        ),
      );
      final missing = await map.waitForEvent<MapEventStyleImageMissing>(
        since: since,
      );
      expect(missing.id, 'missing-icon');
    });

    testWidgets('report a source whose data changed', (tester) async {
      final map = await pumpMap(tester);
      GeoJsonData collection(List<Object> coordinates) => .json({
        'type': 'FeatureCollection',
        'features': [
          for (final point in coordinates)
            {
              'type': 'Feature',
              'geometry': {'type': 'Point', 'coordinates': point},
            },
        ],
      });
      final beforeAdd = map.events.length;
      await map.style.sources.add(
        GeoJsonSource.data(id: 'changing', data: collection([])),
      );
      // Native maps don't report the added source, web maps do. Once the map
      // is idle, the event of the added source has arrived where there is one.
      await map.waitForEvent<MapEventIdle>(since: beforeAdd);
      final since = map.events.length;
      await map.style.sources.updateGeoJsonData(
        'changing',
        collection([
          [1, 1],
        ]),
      );
      await map.waitForEvent<MapEventSourceChanged>(
        since: since,
        where: (event) => event.sourceId == 'changing',
      );
    });

    testWidgets('report rendered frames while a callback listens', (
      tester,
    ) async {
      final frames = <MapEventRenderFrame>[];
      await tester.pumpWidget(
        MapApp(options: offlineOptions(), onRenderFrame: frames.add),
      );
      final deadline = DateTime.now().add(defaultTimeout);
      while (frames.isEmpty && DateTime.now().isBefore(deadline)) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(frames, isNotEmpty);
      if (!kIsWeb) {
        expect(frames.last.stats, isNotNull);
        expect(frames.last.fullyRendered, isNotNull);
      }
    });

    testWidgets('report tiles, glyphs and sprites as they load', (
      tester,
    ) async {
      final server = await _ResourceServer.start();
      addTearDown(server.close);
      final tiles = <MapEventTile>[];
      final glyphs = <MapEventGlyphs>[];
      final sprites = <MapEventSprite>[];
      final views = <MapEventRenderMap>[];
      final map = await pumpMap(
        tester,
        options: offlineOptions(zoom: 0),
        children: [
          MapChild(
            onTile: tiles.add,
            onGlyphs: glyphs.add,
            onSprite: sprites.add,
            onRenderMap: views.add,
          ),
        ],
      );
      // The map registers the map child after the frame that mounts it, so the
      // style with the resources loads after that.
      await tester.pump();
      views.clear();
      await map.setOptions(
        MapOptions(
          style: MapStyle.json(server.style),
          initCamera: const CameraUpdate.position(zoom: 0),
        ),
      );
      await map.pumpUntil(
        () =>
            tiles.any(
              (tile) =>
                  tile.sourceId == 'raster' &&
                  tile.operation == MapTileOperation.endParse,
            ) &&
            glyphs.any((g) => g.state == MapResourceState.loaded) &&
            sprites.any((s) => s.state == MapResourceState.loaded) &&
            views.isNotEmpty,
        reason: () =>
            'waiting for tiles, glyphs, sprites and a rendered view, got '
            '$tiles, $glyphs, $sprites, $views',
      );
      final tile = tiles.firstWhere((tile) => tile.sourceId == 'raster');
      expect(tile.z, 0);
      expect(tile.x, 0);
      expect(tile.y, 0);
      expect(tile.overscaledZ, greaterThanOrEqualTo(tile.z));
      // Each is reported as requested and as loaded, not always in order.
      for (final state in MapResourceState.values) {
        final glyph = glyphs.firstWhere((glyph) => glyph.state == state);
        expect(glyph.fontStack, ['Test Sans']);
        expect(glyph.first, 0);
        expect(glyph.last, 255);
        final sprite = sprites.firstWhere((sprite) => sprite.state == state);
        expect(sprite.url, server.spriteUrl);
        expect(sprite.id, 'default');
      }
      expect(views.first.fullyRendered, isTrue);
      expect(server.requests, containsAll(['tiles', 'fonts', 'sprite']));
    }, skip: kIsWeb);

    testWidgets('report glyphs and sprites that fail to load as errors', (
      tester,
    ) async {
      final server = await _ResourceServer.start(fail: true);
      addTearDown(server.close);
      final map = await pumpMap(
        tester,
        options: MapOptions(
          style: MapStyle.json(server.style),
          initCamera: const CameraUpdate.position(zoom: 0),
        ),
      );
      final glyphs = await map.waitForEvent<MapEventError>(
        where: (error) => error.kind == MapErrorKind.glyphs,
      );
      expect(glyphs.message, isNotEmpty);
      final sprite = await map.waitForEvent<MapEventError>(
        where: (error) => error.kind == MapErrorKind.sprite,
      );
      expect(sprite.message, isNotEmpty);
    }, skip: kIsWeb);

    testWidgets('report events to a map child added after creation', (
      tester,
    ) async {
      final shown = ValueNotifier(false);
      addTearDown(shown.dispose);
      final frames = <MapEventRenderFrame>[];
      final moves = <MapEventCameraMove>[];
      final map = await pumpMap(
        tester,
        children: [
          ValueListenableBuilder(
            valueListenable: shown,
            builder: (context, shown, _) => shown
                ? MapChild(onRenderFrame: frames.add, onCameraMove: moves.add)
                : const SizedBox.shrink(),
          ),
        ],
      );
      shown.value = true;
      // The map registers the map child after the frame that mounts it.
      await tester.pump();
      await tester.pump();
      // A browser only renders a frame when the map changes.
      await map.controller.moveCamera(
        const CameraUpdate.position(center: Geographic(lon: 10, lat: 20)),
      );
      await map.pumpUntil(
        () => moves.isNotEmpty && frames.isNotEmpty,
        reason: () => 'waiting for a camera move and a frame in the map child',
      );

      shown.value = false;
      await tester.pump();
      await tester.pump();
      final heard = moves.length;
      final since = map.events.length;
      await map.controller.moveCamera(
        const CameraUpdate.position(center: Geographic(lon: 0, lat: 0)),
      );
      await map.waitForEvent<MapEventCameraMoveEnd>(since: since);
      expect(moves, hasLength(heard));
    });
  });
}

/// A 1x1 PNG.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// Serves a style with a raster tile, glyphs and a sprite on the loopback
/// interface, and records the kinds of requests. With [fail], glyphs and
/// sprites fail with a server error.
class _ResourceServer {
  _ResourceServer._(this._server, {required this.fail}) {
    _server.listen(_serve);
  }

  static Future<_ResourceServer> start({bool fail = false}) async =>
      _ResourceServer._(
        await HttpServer.bind(InternetAddress.loopbackIPv4, 0),
        fail: fail,
      );

  final HttpServer _server;
  final bool fail;
  final requests = <String>{};

  String get _origin => 'http://127.0.0.1:${_server.port}';

  String get spriteUrl => '$_origin/sprite/test';

  String get style => jsonEncode({
    'version': 8,
    'glyphs': '$_origin/fonts/{fontstack}/{range}.pbf',
    'sprite': spriteUrl,
    'sources': {
      'raster': {
        'type': 'raster',
        'tiles': ['$_origin/tiles/{z}/{x}/{y}.png'],
        'tileSize': 256,
        'maxzoom': 0,
      },
      'point': {
        'type': 'geojson',
        'data': {
          'type': 'Feature',
          'properties': <String, Object>{},
          'geometry': {
            'type': 'Point',
            'coordinates': [0, 0],
          },
        },
      },
    },
    'layers': [
      {'id': 'raster', 'type': 'raster', 'source': 'raster'},
      {
        'id': 'label',
        'type': 'symbol',
        'source': 'point',
        'layout': {
          'text-field': 'A',
          'text-font': ['Test Sans'],
          'icon-image': 'pin',
        },
      },
    ],
  });

  Future<void> _serve(HttpRequest request) async {
    final kind = request.uri.pathSegments.first;
    requests.add(kind);
    final response = request.response;
    if (fail && (kind == 'fonts' || kind == 'sprite')) {
      response.statusCode = HttpStatus.internalServerError;
    } else if (kind == 'tiles') {
      response.headers.contentType = ContentType('image', 'png');
      response.add(_png);
    } else if (kind == 'fonts') {
      // An empty glyph range.
      response.headers.contentType = ContentType('application', 'x-protobuf');
    } else if (kind == 'sprite' && request.uri.path.endsWith('.json')) {
      response.headers.contentType = ContentType.json;
      response.write(
        jsonEncode({
          'pin': {'x': 0, 'y': 0, 'width': 1, 'height': 1, 'pixelRatio': 1},
        }),
      );
    } else if (kind == 'sprite' && request.uri.path.endsWith('.png')) {
      response.headers.contentType = ContentType('image', 'png');
      response.add(_png);
    } else {
      response.statusCode = HttpStatus.notFound;
    }
    await response.close();
  }

  Future<void> close() => _server.close(force: true);
}
