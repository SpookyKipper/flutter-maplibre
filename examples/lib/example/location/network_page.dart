import 'package:flutter/foundation.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Watches and changes the requests of the maps with [MapLibreNetwork].
@immutable
class NetworkPage extends StatefulWidget {
  const NetworkPage({super.key});

  @override
  State<NetworkPage> createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  final _counts = <MapResourceKind, int>{};
  final _recent = <String>[];
  var _header = false;

  @override
  void initState() {
    super.initState();
    MapLibreNetwork.requestTransform = _transform;
  }

  @override
  void dispose() {
    MapLibreNetwork.requestTransform = null;
    MapLibreNetwork.offline = false;
    super.dispose();
  }

  /// Counts each request, and adds a header while [_header] is on.
  RequestChange? _transform(String url, MapResourceKind kind) {
    _counts.update(kind, (count) => count + 1, ifAbsent: () => 1);
    _recent.insert(0, url);
    if (_recent.length > 20) _recent.removeLast();
    // A request can start while the app builds, so rebuild afterwards.
    Future.microtask(() {
      if (mounted) setState(() {});
    });
    return _header ? const RequestChange(headers: {'X-Example': 'yes'}) : null;
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'MapLibreNetwork.requestTransform sees every request of every map '
        'and can change its URL and headers, for example to add an access '
        'token. MapLibreNetwork.offline stops all requests, so the maps show '
        'only cached and offline tiles.',
      ),
      options: [
        if (!kIsWeb)
          OptionSwitch(
            label: 'Offline',
            subtitle: 'Only cached and downloaded tiles',
            value: MapLibreNetwork.offline,
            onChanged: (value) =>
                setState(() => MapLibreNetwork.offline = value),
          ),
        OptionSwitch(
          label: 'Send a header',
          subtitle: 'X-Example: yes',
          value: _header,
          onChanged: (value) => setState(() => _header = value),
        ),
        const OptionHeading('Requests by kind'),
        for (final MapEntry(key: kind, value: count) in _counts.entries)
          OptionStatus('${kind.name}: $count'),
        const OptionHeading('Recent requests'),
        for (final url in _recent)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              url,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
      body: const MapLibreMap(
        options: MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 19.04, lat: 47.5),
            zoom: 12,
          ),
        ),
        children: [SourceAttribution()],
      ),
    );
  }
}
