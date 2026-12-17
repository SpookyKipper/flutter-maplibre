import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/map_renderer.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

import 'offscreen_target.dart';

/// A PNG of one transparent pixel.
final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

Uint8List _json(Object? value) => utf8.encode(jsonEncode(value));

/// A style on `app://` whose tiles, GeoJSON, glyphs and sprite are on
/// `app://` too.
final Map<String, Object?> _style = {
  'version': 8,
  'glyphs': 'app://fonts/{fontstack}/{range}.pbf',
  'sprite': 'app://sprite',
  'sources': {
    'points': {'type': 'geojson', 'data': 'app://points.geojson'},
    'raster': {
      'type': 'raster',
      'tiles': ['app://tiles/{z}/{x}/{y}.png'],
      'tileSize': 256,
    },
  },
  'layers': [
    {'id': 'raster', 'type': 'raster', 'source': 'raster'},
    {
      'id': 'labels',
      'type': 'symbol',
      'source': 'points',
      'layout': {
        'text-field': 'A',
        'text-font': ['Sans'],
        'icon-image': 'dot',
      },
    },
  ],
};

final Map<String, Object?> _points = {
  'type': 'FeatureCollection',
  'features': [
    {
      'type': 'Feature',
      'properties': {'name': 'served'},
      'geometry': {
        'type': 'Point',
        'coordinates': [0, 0],
      },
    },
  ],
};

/// Answers the requests of [_style].
ResourceResponse _serve(ResourceRequest request) {
  final url = request.url;
  return switch (request.kind) {
    MapResourceKind.style => .bytes(_json(_style)),
    MapResourceKind.source => .bytes(_json(_points)),
    MapResourceKind.tile => .bytes(_png),
    MapResourceKind.spriteJson => .bytes(
      _json({
        'dot': {'x': 0, 'y': 0, 'width': 1, 'height': 1, 'pixelRatio': 1},
      }),
    ),
    MapResourceKind.spriteImage => .bytes(_png),
    MapResourceKind.glyphs => const .noContent(),
    _ => .error('unexpected request for $url'),
  };
}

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
  tearDown(MapLibreNetwork.reset);

  /// A map that loads [style].
  Future<MapRenderer> create(String style) async {
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 64, height: 64, scaleFactor: 1),
      localIdeographs: false,
      setUp: (map) => map.setStyle(mln.JsonDocument.url(style)),
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    renderer.start();
    return renderer;
  }

  /// Waits until [done] returns true.
  Future<void> until(String what, FutureOr<bool> Function() done) async {
    final deadline = DateTime.now().add(const Duration(seconds: 20));
    while (!await done()) {
      if (DateTime.now().isAfter(deadline)) fail('Timed out waiting for $what');
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  /// The features of the source [id], or none while it is loading.
  Future<List<mln.SourceFeature>> features(MapRenderer renderer, String id) =>
      renderer.map.querySourceFeatures(id);

  test('serves a style, its sources, tiles, glyphs and sprite on a custom '
      'scheme', () async {
    final requests = <ResourceRequest>[];
    final transformed = <String>[];
    MapLibreNetwork.requestTransform = (url, kind) {
      transformed.add(url);
      return null;
    };
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [ResourceRoute(urlPrefix: 'app://')],
      callback: (request) async {
        requests.add(request);
        await Future<void>.delayed(Duration.zero);
        return _serve(request);
      },
    );
    final renderer = await create('app://style.json');
    const kinds = {
      MapResourceKind.style,
      MapResourceKind.source,
      MapResourceKind.tile,
      MapResourceKind.glyphs,
      MapResourceKind.spriteJson,
      MapResourceKind.spriteImage,
    };
    await until('every kind of request', () {
      renderer.demandFrame();
      return {for (final r in requests) r.kind}.containsAll(kinds);
    });
    await until(
      'the served GeoJSON',
      () async => (await features(renderer, 'points')).isNotEmpty,
    );
    expect(
      (await features(renderer, 'points')).single.feature,
      containsPair('properties', {'name': 'served'}),
    );
    expect(requests.map((r) => r.url), contains('app://style.json'));
    expect(requests.map((r) => r.url), contains('app://points.geojson'));
    expect(
      requests.map((r) => r.url),
      contains(matches(RegExp(r'^app://tiles/\d+/\d+/\d+\.png$'))),
    );
    // The transform only changes requests that the provider passes on.
    expect(transformed, isNot(contains(startsWith('app://'))));
  });

  test('passes requests through to the usual loading', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    server.listen((request) {
      request.response
        ..headers.contentType = ContentType.json
        ..add(_json(_points));
      unawaited(request.response.close());
    });
    final points = 'http://127.0.0.1:${server.port}/points.geojson';
    final requests = <ResourceRequest>[];
    final transformed = <String>[];
    MapLibreNetwork.requestTransform = (url, kind) {
      transformed.add(url);
      return null;
    };
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [
        ResourceRoute(urlPrefix: 'app://', kinds: {MapResourceKind.style}),
        ResourceRoute(urlPrefix: 'http://127.0.0.1:'),
      ],
      callback: (request) {
        requests.add(request);
        return switch (request.kind) {
          MapResourceKind.style => .bytes(
            _json({
              'version': 8,
              'sources': {
                'points': {'type': 'geojson', 'data': points},
              },
              'layers': [
                {'id': 'points', 'type': 'circle', 'source': 'points'},
              ],
            }),
          ),
          _ => const .passThrough(),
        };
      },
    );
    final renderer = await create('app://style.json');
    await until(
      'the passed through GeoJSON',
      () async => (await features(renderer, 'points')).isNotEmpty,
    );
    expect(requests.map((r) => r.url), ['app://style.json', points]);
    // The request that the provider passed on went through the transform.
    expect(transformed, [points]);
  });

  test('fails the request when the callback throws', () async {
    final errors = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = onError);
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [ResourceRoute(urlPrefix: 'app://')],
      callback: (request) => throw StateError('no ${request.url}'),
    );
    await expectLater(
      create('app://style.json'),
      throwsA(isA<mln.MaplibreException>()),
    );
    expect(errors.single.exception, isA<StateError>());
  });

  test('removing the provider stops serving requests', () async {
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [ResourceRoute(urlPrefix: 'app://')],
      callback: _serve,
    );
    final renderer = await create('app://style.json');
    MapLibreNetwork.resourceProvider = null;
    await expectLater(
      renderer.map.setStyle(const mln.JsonDocument.url('app://other.json')),
      throwsA(isA<mln.MaplibreException>()),
    );
  });

  test('answers to cancelled requests are dropped quietly', () async {
    final errors = <FlutterErrorDetails>[];
    final onError = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = onError);
    final held = <ResourceRequest>[];
    final release = Completer<void>();
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [ResourceRoute(urlPrefix: 'app://')],
      callback: (request) async {
        if (request.kind == MapResourceKind.style) return _serve(request);
        held.add(request);
        await release.future;
        return _serve(request);
      },
    );
    final renderer = await create('app://style.json');
    await until('held requests', () {
      renderer.demandFrame();
      return held.isNotEmpty;
    });
    // A new style drops the requests of the old one.
    await renderer.map.setStyle(
      const mln.JsonDocument.text({
        'version': 8,
        'sources': <String, Object?>{},
        'layers': <Object?>[],
      }),
    );
    await until('cancelled requests', () => held.any((r) => r.isCancelled));
    release.complete();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    expect(errors, isEmpty);
  });
}
