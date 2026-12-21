import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/maplibre_debug.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class DebuggingPage extends StatefulWidget {
  const DebuggingPage({super.key});

  static const location = '/debugging';

  @override
  State<DebuggingPage> createState() => _DebuggingPageState();
}

/// Lists the messages of [MapLibreLog] below the map, and draws the debug
/// overlays of `maplibre_debug` over it when the app was built with
/// the plugin.
class _DebuggingPageState extends State<DebuggingPage> {
  static const _collisionBoxesId = 'debug-collision-boxes';
  static const _tileBoundariesId = 'debug-tile-boundaries';

  final _messages = <MapLogMessage>[];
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
    return Scaffold(
      appBar: AppBar(title: const Text('Debugging')),
      body: Column(
        children: [
          _overlaySwitches(),
          Expanded(
            flex: 2,
            child: MapLibreMap(
              options: const MapOptions(
                initCamera: CameraUpdate.position(
                  center: Geographic(lon: 9.17, lat: 47.68),
                  zoom: 7,
                ),
              ),
              onStyleLoaded: (style) {
                // The plugin has loaded or failed by now, which decides
                // whether the switches show.
                setState(() => _style = style);
                _showOverlays();
              },
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final message = _messages[index];
                return ListTile(
                  dense: true,
                  leading: Icon(switch (message.severity) {
                    MapLogSeverity.info => Icons.info_outline,
                    MapLogSeverity.warning => Icons.warning_amber,
                    MapLogSeverity.error => Icons.error_outline,
                  }),
                  title: Text(message.message),
                  subtitle: Text(message.category.name),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _overlaySwitches() {
    if (!const DebugOverlaysPlugin().isAvailable) {
      return const Padding(
        padding: EdgeInsets.all(8),
        child: Text(
          'Debug overlays are not available: build the app with rustup '
          'installed to include the plugin. Not available on web.',
        ),
      );
    }
    return Wrap(
      alignment: WrapAlignment.center,
      children: [
        _overlaySwitch('Collision boxes', _collisionBoxes, (value) {
          _collisionBoxes = value;
        }),
        _overlaySwitch('Tile boundaries', _tileBoundaries, (value) {
          _tileBoundaries = value;
        }),
      ],
    );
  }

  Widget _overlaySwitch(
    String label,
    bool value,
    void Function(bool value) onChanged,
  ) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(label),
      Switch(
        value: value,
        onChanged: (value) {
          setState(() => onChanged(value));
          _showOverlays();
        },
      ),
    ],
  );

  /// Adds or removes the overlay layers to match the switches.
  void _showOverlays() {
    final layers = _style?.layers;
    if (layers == null || !const DebugOverlaysPlugin().isAvailable) return;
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
    final sourceId = _style?.sources.firstOrNull?.id;
    if (_tileBoundaries && tileBoundaries == null && sourceId != null) {
      layers.add(
        TileBoundariesStyleLayer(id: _tileBoundariesId, sourceId: sourceId),
      );
    } else if (!_tileBoundaries && tileBoundaries != null) {
      layers.remove(_tileBoundariesId);
    }
  }
}
