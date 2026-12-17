import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

import 'shared/recording_style_backend.dart';

void main() {
  tearDown(PlatformSourceTypes.reset);

  TileRequest request({Map<String, Object?> options = const {}}) => TileRequest(
    sourceId: 's',
    options: options,
    tile: const TileCoordinates(z: 1, x: 1, y: 0),
  );

  group('MapLibreRegistry', () {
    test('keeps the source types in order', () {
      final a = SourceType.geometry(
        name: 'a',
        fetchTile: (_) => const .empty(),
      );
      final b = SourceType.raster(name: 'b', fetchTile: (_) => const .empty());
      MapLibreRegistry.addSourceType(a);
      MapLibreRegistry.addSourceType(b);
      expect(PlatformSourceTypes.sourceTypes, [a, b]);
      expect(PlatformSourceTypes.sourceType('b'), b);
      expect(PlatformSourceTypes.sourceType('c'), isNull);
    });

    test('rejects empty, spec and taken names', () {
      SourceType type(String name) =>
          SourceType.geometry(name: name, fetchTile: (_) => const .empty());
      MapLibreRegistry.addSourceType(type('a'));
      expect(
        () => MapLibreRegistry.addSourceType(type('a')),
        throwsArgumentError,
      );
      expect(
        () => MapLibreRegistry.addSourceType(type('')),
        throwsArgumentError,
      );
      expect(
        () => MapLibreRegistry.addSourceType(type('geojson')),
        throwsArgumentError,
      );
    });

    test('rejects what the map rejects', () {
      SourceType type({
        int minZoom = 0,
        int maxZoom = 22,
        int tileSize = 512,
      }) => SourceType.raster(
        name: 'r',
        fetchTile: (_) => const .empty(),
        minZoom: minZoom,
        maxZoom: maxZoom,
        tileSize: tileSize,
      );
      for (final bad in [
        type(tileSize: 300),
        type(tileSize: 0),
        type(tileSize: 16384),
        type(minZoom: -1),
        type(maxZoom: 33),
        type(minZoom: 10, maxZoom: 5),
      ]) {
        expect(() => MapLibreRegistry.addSourceType(bad), throwsArgumentError);
      }
      expect(PlatformSourceTypes.sourceTypes, isEmpty);
      MapLibreRegistry.addSourceType(
        type(minZoom: 32, maxZoom: 32, tileSize: 8192),
      );
      PlatformSourceTypes.reset();
      MapLibreRegistry.addSourceType(type(tileSize: 1, maxZoom: 0));
    });

    test('rejects a custom elevation encoding', () {
      expect(
        () => MapLibreRegistry.addSourceType(
          SourceType.rasterDem(
            name: 'dem',
            fetchTile: (_) => const .empty(),
            encoding: const RasterDemCustomEncoding(
              redFactor: 1,
              greenFactor: 1,
              blueFactor: 1,
              baseShift: 0,
            ),
          ),
        ),
        throwsArgumentError,
      );
    });

    test('takes no source type once built', () {
      final a = SourceType.geometry(
        name: 'a',
        fetchTile: (_) => const .empty(),
      );
      MapLibreRegistry.addSourceType(a);
      expect(PlatformSourceTypes.build(), [a]);
      expect(PlatformSourceTypes.isBuilt, isTrue);
      expect(
        () => MapLibreRegistry.addSourceType(
          SourceType.geometry(name: 'b', fetchTile: (_) => const .empty()),
        ),
        throwsStateError,
      );
    });
  });

  group('SourceType', () {
    test('passes the answer of a geometry source type', () async {
      final type = SourceType.geometry(
        name: 'a',
        fetchTile: (request) async => .mvt(Uint8List(0)),
      );
      expect(
        await PlatformSourceTypes.loadTile(type, request()),
        isA<TileResponseMvt>(),
      );
    });

    test('rejects an answer of another kind', () async {
      final geometry = SourceType.geometry(
        name: 'a',
        fetchTile: (_) => .image(Uint8List(1)),
      );
      await expectLater(
        PlatformSourceTypes.loadTile(geometry, request()),
        throwsArgumentError,
      );
      final raster = SourceType.raster(
        name: 'b',
        fetchTile: (_) => const .geoJson(.json({})),
      );
      await expectLater(
        PlatformSourceTypes.loadTile(raster, request()),
        throwsArgumentError,
      );
      final dem = SourceType.rasterDem(
        name: 'c',
        fetchTile: (_) => .image(Uint8List(1)),
      );
      expect(
        await PlatformSourceTypes.loadTile(dem, request()),
        isA<TileResponseImage>(),
      );
    });

    test('takes empty and missing tiles of every kind', () async {
      for (final response in const [
        TileResponse.empty(),
        TileResponse.missing(),
      ]) {
        final raster = SourceType.raster(name: 'r', fetchTile: (_) => response);
        expect(await PlatformSourceTypes.loadTile(raster, request()), response);
      }
    });

    test('passes what the provider throws', () async {
      final type = SourceType.geometry(
        name: 'a',
        fetchTile: (_) => throw StateError('no data'),
      );
      await expectLater(
        PlatformSourceTypes.loadTile(type, request()),
        throwsStateError,
      );
    });
  });

  group('TileCoordinates', () {
    test('cover their part of the world', () {
      final world = const TileCoordinates(z: 0, x: 0, y: 0).bounds();
      expect(world.west, -180);
      expect(world.east, 180);
      expect(world.north, closeTo(85.0511, 1e-4));
      expect(world.south, closeTo(-85.0511, 1e-4));
      final northEast = const TileCoordinates(z: 1, x: 1, y: 0).bounds();
      expect(northEast.west, 0);
      expect(northEast.south, closeTo(0, 1e-9));
      // The same tile counts its rows from the south in tms.
      final tms = const TileCoordinates(
        z: 1,
        x: 1,
        y: 0,
      ).bounds(scheme: TileScheme.tms);
      expect(tms.north, closeTo(0, 1e-9));
      expect(request().bounds, northEast);
    });

    test('compare by value', () {
      expect(
        const TileCoordinates(z: 1, x: 2, y: 3),
        const TileCoordinates(z: 1, x: 2, y: 3),
      );
      expect(
        const TileCoordinates(z: 1, x: 2, y: 3),
        isNot(const TileCoordinates(z: 1, x: 2, y: 4)),
      );
    });
  });

  group('PluginSource', () {
    test('writes its type over its options', () {
      const source = PluginSource(
        id: 's',
        type: 'grid',
        options: {'type': 'other', 'step': 2},
      );
      expect(source.toJson(), {'type': 'grid', 'step': 2});
    });

    test('is read from a style for a registered type only', () {
      MapLibreRegistry.addSourceType(
        SourceType.geometry(name: 'grid', fetchTile: (_) => const .empty()),
      );
      expect(
        Source.fromJson('s', const {'type': 'grid', 'step': 2}),
        isA<PluginSource>().having((s) => s.type, 'type', 'grid').having(
          (s) => s.options,
          'options',
          {'step': 2},
        ),
      );
      expect(
        Source.fromJson('s', const {'type': 'unknown'}),
        isNot(isA<PluginSource>()),
      );
    });
  });

  group('StyleSources.invalidateTiles', () {
    test('reaches the map for a plugin source', () async {
      final backend = RecordingStyleBackend();
      final sources = StyleSources(backend);
      await sources.add(const PluginSource(id: 'p', type: 'grid'));
      await sources.invalidateTiles('p');
      await sources.invalidateTiles(
        'p',
        tiles: const .tile(TileCoordinates(z: 0, x: 0, y: 0)),
      );
      expect(backend.calls, [
        'addSource p',
        'invalidateSourceTiles p SourceTileSelectionAll',
        'invalidateSourceTiles p SourceTileSelectionTile',
      ]);
    });

    test('rejects missing and other sources', () async {
      final sources = StyleSources(RecordingStyleBackend());
      await sources.add(const GeoJsonSource.url(id: 'g', url: 'https://g'));
      await expectLater(sources.invalidateTiles('g'), throwsArgumentError);
      await expectLater(sources.invalidateTiles('x'), throwsArgumentError);
    });
  });
}
