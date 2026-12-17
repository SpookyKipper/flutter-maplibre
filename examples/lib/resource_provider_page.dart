import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// A map whose style and GeoJSON come from the app on the `app://` scheme,
/// served by [MapLibreNetwork.resourceProvider].
@immutable
class ResourceProviderPage extends StatefulWidget {
  const ResourceProviderPage({super.key});

  static const location = '/resource-provider';

  @override
  State<ResourceProviderPage> createState() => _ResourceProviderPageState();
}

class _ResourceProviderPageState extends State<ResourceProviderPage> {
  static const Map<String, Object> _style = {
    'version': 8,
    'sources': {
      'lake': {'type': 'geojson', 'data': 'app://geojson/lake-constance.json'},
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': '#e8f0d8'},
      },
      {
        'id': 'lake',
        'type': 'fill',
        'source': 'lake',
        'paint': {'fill-color': '#3f8edb'},
      },
    ],
  };

  @override
  void initState() {
    super.initState();
    MapLibreNetwork.resourceProvider = ResourceProvider(
      routes: const [ResourceRoute(urlPrefix: 'app://')],
      callback: _serve,
    );
  }

  @override
  void dispose() {
    MapLibreNetwork.resourceProvider = null;
    super.dispose();
  }

  /// The paths of the app's assets.
  static final Future<Set<String>> _assets = AssetManifest.loadFromAssetBundle(
    rootBundle,
  ).then((manifest) => manifest.listAssets().toSet());

  /// Serves the style, and files of the app's assets under `app://`.
  static Future<ResourceResponse> _serve(ResourceRequest request) async {
    if (request.url == 'app://style.json') {
      return .bytes(utf8.encode(jsonEncode(_style)));
    }
    final path = 'assets/${request.url.substring('app://'.length)}';
    final assets = await _assets;
    if (!assets.contains(path)) return const .notFound();
    final data = await rootBundle.load(path);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    // A ranged request, such as one of a `pmtiles://` source, wants only
    // the bytes of its range.
    final range = request.range;
    if (range == null) return .bytes(bytes);
    return .bytes(
      Uint8List.sublistView(
        bytes,
        math.min(range.start, bytes.length),
        math.min(range.end + 1, bytes.length),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Resource Provider')),
    body: const MapLibreMap(
      options: MapOptions(
        style: .url('app://style.json'),
        initCamera: .position(
          center: Geographic(lon: 9.4, lat: 47.6),
          zoom: 8.5,
        ),
      ),
    ),
  );
}
