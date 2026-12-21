import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/maplibre_debug.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the messages of the map log, [MapLibreLog], and the debug overlays
/// of `maplibre_debug` when the app was built with the plugin.
@immutable
class DebuggingPage extends StatefulWidget {
  const DebuggingPage({super.key});

  @override
  State<DebuggingPage> createState() => _DebuggingPageState();
}

class _DebuggingPageState extends State<DebuggingPage> {
  static const _collisionBoxesId = 'debug-collision-boxes';
  static const _tileBoundariesId = 'debug-tile-boundaries';

  final _messages = <MapLogMessage>[];
  var _brokenSource = false;
  StyleController? _style;
  var _collisionBoxes = false;
  var _tileBoundaries = false;

  @override
  void initState() {
    super.initState();
    MapLibreLog.onMessage = (message) {
      if (!mounted) return;
      setState(() {
        _messages.insert(0, message);
        if (_messages.length > 200) _messages.removeLast();
      });
    };
  }

  @override
  void dispose() {
    MapLibreLog.onMessage = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'MapLibreLog.onMessage receives the warnings and errors of the map, '
        'such as tiles that fail to load or style changes that the map '
        'rejects. Add a source with a broken URL to see one. The '
        'maplibre_debug plugin draws collision boxes and tile boundaries.',
      ),
      options: [
        if (const DebugOverlaysPlugin().isAvailable) ...[
          OptionSwitch(
            label: 'Collision boxes',
            value: _collisionBoxes,
            onChanged: (value) {
              setState(() => _collisionBoxes = value);
              _showOverlays();
            },
          ),
          OptionSwitch(
            label: 'Tile boundaries',
            value: _tileBoundaries,
            onChanged: (value) {
              setState(() => _tileBoundaries = value);
              _showOverlays();
            },
          ),
        ] else
          const OptionStatus(
            'Debug overlays are not available: build the app with rustup '
            'installed to include the plugin. Not available on web.',
          ),
        OptionSwitch(
          label: 'Broken source',
          subtitle: 'Tiles from a host that does not exist',
          value: _brokenSource,
          onChanged: (value) => setState(() => _brokenSource = value),
        ),
        OptionHeading('${_messages.length} messages'),
        for (final message in _messages.take(50))
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(switch (message.severity) {
              MapLogSeverity.info => Icons.info_outline,
              MapLogSeverity.warning => Icons.warning_amber,
              MapLogSeverity.error => Icons.error_outline,
            }),
            title: Text(message.message),
            subtitle: Text(message.category.name),
          ),
      ],
      body: MapLibreMap(
        key: ValueKey(_brokenSource),
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 19.4, lat: 52),
            zoom: 6.5,
          ),
        ),
        onStyleLoaded: (style) async {
          // The plugin has loaded or failed by now, which decides whether
          // the switches show.
          setState(() => _style = style);
          _showOverlays();
          if (!_brokenSource) return;
          await style.sources.add(
            const RasterSource.tiles(
              id: 'broken',
              tiles: ['https://tiles.invalid/{z}/{x}/{y}.png'],
            ),
          );
          await style.layers.add(
            RasterStyleLayer(id: 'broken', sourceId: 'broken'),
          );
        },
        children: const [SourceAttribution()],
      ),
    );
  }

  /// Adds or removes the overlay layers to match the switches.
  void _showOverlays() {
    final style = _style;
    if (style == null || !const DebugOverlaysPlugin().isAvailable) return;
    final layers = style.layers;
    final collisionBoxes = layers.get<CollisionBoxesStyleLayer>(
      _collisionBoxesId,
    );
    if (_collisionBoxes && collisionBoxes == null) {
      layers.add(CollisionBoxesStyleLayer(id: _collisionBoxesId));
    } else if (!_collisionBoxes && collisionBoxes != null) {
      layers.remove(_collisionBoxesId);
    }
    final tileBoundaries = layers.get<TileBoundariesStyleLayer>(
      _tileBoundariesId,
    );
    // The first source of the style, usually its base map tiles.
    final sourceId = style.sources.firstOrNull?.id;
    if (_tileBoundaries && tileBoundaries == null && sourceId != null) {
      layers.add(
        TileBoundariesStyleLayer(id: _tileBoundariesId, sourceId: sourceId),
      );
    } else if (!_tileBoundaries && tileBoundaries != null) {
      layers.remove(_tileBoundariesId);
    }
  }
}
