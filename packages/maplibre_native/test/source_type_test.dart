import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/map_renderer.dart';
import 'package:maplibre_native/src/registry.dart';
import 'package:maplibre_native/src/style_controller.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

import 'offscreen_target.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// The requests of the source types, by source id.
  final requests = <String, List<TileRequest>>{};

  /// The value of the `version` property of the points; a change and an
  /// invalidation show the new value.
  var version = 1;

  /// A tile that answers once [release] completes, for the cancellations.
  var release = Completer<void>();

  late Directory cache;
  setUpAll(() {
    cache = Directory.systemTemp.createTempSync('maplibre_native_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
    // One registry for the whole test file, built by the first map.
    MapLibreRegistry.addSourceType(
      SourceType.geometry(
        name: 'test-points',
        maxZoom: 0,
        fetchTile: (request) async {
          requests.putIfAbsent(request.sourceId, () => []).add(request);
          if (request.options['fail'] == true) throw StateError('no data');
          if (request.options['slow'] == true) await release.future;
          final bounds = request.bounds;
          return .geoJson(
            .json({
              'type': 'Feature',
              'properties': {
                'version': version,
                'z': request.tile.z,
                'label': request.options['label'],
              },
              'geometry': {
                'type': 'Point',
                'coordinates': [
                  (bounds.west + bounds.east) / 2,
                  (bounds.south + bounds.north) / 2,
                ],
              },
            }),
          );
        },
      ),
    );
    MapLibreRegistry.addSourceType(
      SourceType.raster(
        name: 'test-wrong',
        fetchTile: (request) => const .geoJson(.json({})),
      ),
    );
  });
  tearDownAll(() => cache.deleteSync(recursive: true));

  /// A map whose style has the plugin source [source] and a circle layer
  /// on it, and the style controller of the map.
  Future<(MapRenderer, StyleControllerNative)> create(
    Map<String, Object?> source,
  ) async {
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 64, height: 64, scaleFactor: 1),
      localIdeographs: false,
      setUp: (map) => map.setStyle(
        mln.JsonDocument.text({
          'version': 8,
          'sources': {'points': source},
          'layers': [
            {
              'id': 'circles',
              'type': 'circle',
              'source': 'points',
              'paint': {'circle-radius': 10},
            },
          ],
        }),
      ),
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    renderer.start();
    final map = renderer.map;
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while ((await map.listStyleLayers()).isEmpty) {
      if (DateTime.now().isAfter(deadline)) fail('The style never loaded');
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    final style = StyleControllerNative(
      map,
      placementTransitions: renderer.setPlacementTransitions,
    );
    addTearDown(style.dispose);
    await style.load();
    return (renderer, style);
  }

  /// The properties of the features at the center of [renderer], once
  /// [until] accepts them.
  Future<List<Map<String, Object?>>> centerFeatures(
    MapRenderer renderer, {
    required bool Function(List<Map<String, Object?>> features) until,
  }) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (true) {
      renderer.demandFrame();
      final features = [
        for (final feature in await renderer.queryRenderedFeatures(
          const mln.RenderedQueryGeometry.point(mln.ScreenPoint(x: 32, y: 32)),
        ))
          (feature.feature! as Map<String, Object?>)['properties']!
              as Map<String, Object?>,
      ];
      if (until(features)) return features;
      if (DateTime.now().isAfter(deadline)) {
        fail('The features at the center stayed $features');
      }
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  test('the registry has the source types', () {
    expect(sharedRegistry(), isNotNull);
    expect(PlatformSourceTypes.isBuilt, isTrue);
    expect(
      () => MapLibreRegistry.addSourceType(
        SourceType.raster(name: 'late', fetchTile: (_) => const .empty()),
      ),
      throwsStateError,
    );
  });

  test('a plugin source shows the GeoJSON of its source type', () async {
    final (renderer, style) = await create({
      'type': 'test-points',
      'label': 'a',
    });
    final features = await centerFeatures(
      renderer,
      until: (features) => features.isNotEmpty,
    );
    expect(features.single, {'version': version, 'z': 0, 'label': 'a'});
    expect(requests['points']!.first.options, {
      'type': 'test-points',
      'label': 'a',
    });
    // The style reads it back as a plugin source.
    expect(
      style.sources['points'],
      isA<PluginSource>().having((s) => s.type, 'type', 'test-points').having(
        (s) => s.options,
        'options',
        {'label': 'a'},
      ),
    );
  });

  test('invalidating the tiles loads them again', () async {
    final (renderer, style) = await create({'type': 'test-points'});
    await centerFeatures(renderer, until: (features) => features.isNotEmpty);
    final before = requests['points']!.length;
    final next = ++version;
    await style.sources.invalidateTiles('points');
    final features = await centerFeatures(
      renderer,
      until: (features) =>
          features.isNotEmpty && features.single['version'] == next,
    );
    expect(features.single['version'], next);
    expect(requests['points']!.length, greaterThan(before));

    // One tile, and a region.
    final again = ++version;
    await style.sources.invalidateTiles(
      'points',
      tiles: const .tile(TileCoordinates(z: 0, x: 0, y: 0)),
    );
    await centerFeatures(
      renderer,
      until: (features) =>
          features.isNotEmpty && features.single['version'] == again,
    );
    final last = ++version;
    await style.sources.invalidateTiles(
      'points',
      tiles: const .region(GeoBox(west: -10, south: -10, east: 10, north: 10)),
    );
    await centerFeatures(
      renderer,
      until: (features) =>
          features.isNotEmpty && features.single['version'] == last,
    );
  });

  test('a source added later asks its source type too', () async {
    final (renderer, style) = await create({'type': 'test-points'});
    await style.layers.remove('circles');
    await style.sources.remove('points');
    await style.sources.add(
      const PluginSource(
        id: 'added',
        type: 'test-points',
        options: {'label': 'added'},
      ),
    );
    await style.layers.add(
      CircleStyleLayer(
        id: 'added',
        sourceId: 'added',
        radius: const .literal(10),
      ),
    );
    final features = await centerFeatures(
      renderer,
      until: (features) => features.isNotEmpty,
    );
    expect(features.single['label'], 'added');
  });

  test('a provider that throws fails the tile and logs it', () async {
    final messages = <MapLogMessage>[];
    MapLibreLog.onMessage = messages.add;
    addTearDown(() => MapLibreLog.onMessage = null);
    final (renderer, _) = await create({'type': 'test-points', 'fail': true});
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!messages.any((m) => m.message.contains('no data'))) {
      if (DateTime.now().isAfter(deadline)) fail('Nothing logged: $messages');
      renderer.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    expect(await centerFeatures(renderer, until: (_) => true), isEmpty);
  });

  test('a tile of the wrong kind is logged', () async {
    final messages = <MapLogMessage>[];
    MapLibreLog.onMessage = messages.add;
    addTearDown(() => MapLibreLog.onMessage = null);
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 64, height: 64, scaleFactor: 1),
      localIdeographs: false,
      setUp: (map) => map.setStyle(
        const mln.JsonDocument.text({
          'version': 8,
          'sources': {
            'wrong': {'type': 'test-wrong'},
          },
          'layers': [
            {'id': 'raster', 'type': 'raster', 'source': 'wrong'},
          ],
        }),
      ),
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    renderer.start();
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (!messages.any((m) => m.message.contains('test-wrong'))) {
      if (DateTime.now().isAfter(deadline)) fail('Nothing logged: $messages');
      renderer.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  });

  test('a cancelled request is marked', () async {
    release = Completer<void>();
    final (renderer, style) = await create({
      'type': 'test-points',
      'slow': true,
    });
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while (requests['points']?.any((r) => r.options['slow'] == true) != true) {
      if (DateTime.now().isAfter(deadline)) fail('No request');
      renderer.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final request = requests['points']!.lastWhere(
      (r) => r.options['slow'] == true,
    );
    // Removing the source cancels its tiles.
    await style.layers.remove('circles');
    await style.sources.remove('points');
    while (!request.isCancelled) {
      if (DateTime.now().isAfter(deadline)) fail('Never cancelled');
      renderer.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    release.complete();
  });

  // The cancel info names no map, so a cancel on map A also marks the
  // request of map B; its answer must still reach map B.
  test('a cancel on one map keeps the tile of another map', () async {
    release = Completer<void>();
    requests.remove('points');
    final (rendererA, styleA) = await create({
      'type': 'test-points',
      'slow': true,
    });
    final (rendererB, _) = await create({'type': 'test-points', 'slow': true});
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    while ((requests['points'] ?? []).where((r) => !r.isCancelled).length < 2) {
      if (DateTime.now().isAfter(deadline)) fail('No requests');
      rendererA.demandFrame();
      rendererB.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final pending = requests['points']!.where((r) => !r.isCancelled).toList();
    await styleA.layers.remove('circles');
    await styleA.sources.remove('points');
    while (!pending.any((r) => r.isCancelled)) {
      if (DateTime.now().isAfter(deadline)) fail('Never cancelled');
      rendererA.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    release.complete();
    final features = await centerFeatures(
      rendererB,
      until: (f) => f.isNotEmpty,
    );
    expect(features, isNotEmpty);
  });
}
