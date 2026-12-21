import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maplibre/maplibre.dart';

import 'shared/test_map.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  runTests();
}

/// The color of the cells that the source type serves.
var _color = '#ff0000';

/// A cell that covers the tile of [request], in [_color].
TileResponse _cell(TileRequest request) {
  final box = request.bounds;
  return .geoJson(
    .json({
      'type': 'Feature',
      'properties': {'color': _color, 'tile': '${request.tile.z}'},
      'geometry': {
        'type': 'Polygon',
        'coordinates': [
          [
            [box.west, box.south],
            [box.east, box.south],
            [box.east, box.north],
            [box.west, box.north],
            [box.west, box.south],
          ],
        ],
      },
    }),
  );
}

/// Whether [runTests] added the source type.
var _added = false;

void runTests() {
  // The registry is built by the first map of the app, so the source type
  // is added before any test runs.
  if (!_added) {
    _added = true;
    MapLibreRegistry.addSourceType(
      const SourceType.geometry(name: 'test-cells', fetchTile: _cell),
    );
  }

  group('Source types', () {
    testWidgets('serve the tiles of a plugin source', (tester) async {
      _color = '#ff0000';
      final map = await pumpMap(
        tester,
        options: MapOptions(
          style: MapStyle.json(
            jsonEncode({
              'version': 8,
              'sources': {
                'cells': {'type': 'test-cells'},
              },
              'layers': [
                {
                  'id': 'cells',
                  'type': 'fill',
                  'source': 'cells',
                  'paint': {
                    'fill-color': ['get', 'color'],
                    'fill-antialias': false,
                  },
                },
              ],
            }),
          ),
          initCamera: const CameraUpdate.position(zoom: 3),
        ),
      );
      expect(map.style.sources['cells'], isA<PluginSource>());
      await map.waitForColorAtCenter('red', 0);
      final features = await map.waitForFeatures(
        map.controller.toScreenLocation(const Geographic(lon: 1, lat: 1)),
        (features) => features.isNotEmpty,
        layerIds: ['cells'],
      );
      expect(features.first.properties['color'], '#ff0000');

      // A change behind the source shows once its tiles load again.
      _color = '#0000ff';
      await map.style.sources.invalidateTiles('cells');
      await map.waitForColorAtCenter('blue', 2);
    });
  });
}
