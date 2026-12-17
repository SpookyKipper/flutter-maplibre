import 'dart:convert';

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

  /// Serves the style, and files of the app's assets under `app://`.
  static Future<ResourceResponse> _serve(ResourceRequest request) async {
    if (request.url == 'app://style.json') {
      return .bytes(utf8.encode(jsonEncode(_style)));
    }
    final path = 'assets/${request.url.substring('app://'.length)}';
    // A missing asset throws, which fails the request.
    final data = await rootBundle.load(path);
    return .bytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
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
