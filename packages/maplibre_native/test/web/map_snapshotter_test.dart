@TestOn('browser')
library;

import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/web/maplibre_plugin.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// A red background with a blue polygon over the western hemisphere.
const _style = '''
{
  "version": 8,
  "sources": {
    "west": {
      "type": "geojson",
      "data": {
        "type": "Polygon",
        "coordinates": [[[-180, -80], [0, -80], [0, 80], [-180, 80], [-180, -80]]]
      }
    }
  },
  "layers": [
    {"id": "background", "type": "background", "paint": {"background-color": "#ff0000"}},
    {"id": "west", "type": "fill", "source": "west", "paint": {"fill-color": "#0000ff"}}
  ]
}
''';

// Loads the WebAssembly runtime from the CDN, as an app does.
void main() {
  setUpAll(() => MapLibrePlatform.instance = MapLibrePluginWeb());

  test('renders a style offscreen with the runtime', () async {
    final png = await MapSnapshotter.takeSnapshot(
      style: const MapStyle.json(_style),
      size: const ui.Size(64, 48),
      pixelRatio: 2,
      camera: const CameraUpdate.position(
        center: Geographic(lon: 0, lat: 0),
        zoom: 3,
      ),
    );
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    final pixels = (await image.toByteData())!;
    expect((image.width, image.height), (128, 96));
    expect(pixels.getUint32((48 * 128 + 4) * 4), 0x0000ffff);
    expect(pixels.getUint32((48 * 128 + 123) * 4), 0xff0000ff);
  });

  test('a style that fails to load fails the snapshot', () async {
    await expectLater(
      MapSnapshotter.takeSnapshot(
        style: const MapStyle.url('http://127.0.0.1:9/style.json'),
        size: const ui.Size(16, 16),
        pixelRatio: 1,
      ),
      throwsA(isA<MapSnapshotException>()),
    );
  });
}
