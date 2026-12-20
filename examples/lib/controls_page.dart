import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

const _demSourceId = 'terrain-dem';

@immutable
class ControlsPage extends StatefulWidget {
  const ControlsPage({super.key});

  static const location = '/controls';

  @override
  State<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends State<ControlsPage> {
  bool _globe = false;
  bool _terrain = false;
  bool _fullscreen = false;
  StyleController? _style;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _fullscreen ? null : AppBar(title: const Text('Map Controls')),
      body: MapLibreMap(
        options: const MapOptions(
          initCamera: CameraUpdate.position(
            zoom: 8,
            center: Geographic(lon: 9.45, lat: 47.6),
          ),
        ),
        onStyleLoaded: (style) async {
          _style = style;
          if (_globe) style.setProjection(const .literal(.globe));
          // Mapterhorn's heights, in the Terrarium encoding, which its
          // TileJSON doesn't state.
          await style.sources.add(
            const RasterDemSource.url(
              id: _demSourceId,
              url: 'https://tiles.mapterhorn.com/tilejson.json',
              encoding: RasterDemTerrariumEncoding(),
            ),
          );
          _applyTerrain();
        },
        children: [
          const SourceAttribution(),
          MapControlButtons(
            globe: _globe,
            onGlobePressed: () {
              setState(() => _globe = !_globe);
              _style?.setProjection(.literal(_globe ? .globe : .mercator));
            },
            terrain: _terrain,
            onTerrainPressed: () {
              setState(() => _terrain = !_terrain);
              _applyTerrain();
            },
            fullscreen: _fullscreen,
            onFullscreenPressed: () =>
                setState(() => _fullscreen = !_fullscreen),
          ),
        ],
      ),
    );
  }

  void _applyTerrain() => _style?.setTerrain(
    _terrain ? const StyleTerrain(sourceId: _demSourceId) : null,
  );
}
