import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// Adds the `tile-grid` source type of [StyleSourcesTypePage]. The registry
/// is built by the first map, so `main` calls it.
void addTileGridSourceType() => MapLibreRegistry.addSourceType(
  const SourceType.geometry(name: 'tile-grid', fetchTile: _gridTile),
);

/// Whether the grid labels its tiles with their coordinates or their zoom
/// level, a setting that the source type reads for every tile.
var _labelCoordinates = true;

/// The outline of the tile of [request] and a label at its center.
TileResponse _gridTile(TileRequest request) {
  final box = request.bounds;
  final TileCoordinates(:z, :x, :y) = request.tile;
  return .geoJson(
    .json({
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'properties': <String, Object?>{},
          'geometry': {
            'type': 'LineString',
            'coordinates': [
              [box.west, box.south],
              [box.east, box.south],
              [box.east, box.north],
              [box.west, box.north],
              [box.west, box.south],
            ],
          },
        },
        {
          'type': 'Feature',
          'properties': {'label': _labelCoordinates ? '$z/$x/$y' : 'zoom $z'},
          'geometry': {
            'type': 'Point',
            'coordinates': [
              (box.west + box.east) / 2,
              (box.south + box.north) / 2,
            ],
          },
        },
      ],
    }),
  );
}

@immutable
class StyleSourcesTypePage extends StatefulWidget {
  const StyleSourcesTypePage({super.key});

  static const location = '/style-sources/source-type';

  @override
  State<StyleSourcesTypePage> createState() => _StyleSourcesTypePageState();
}

class _StyleSourcesTypePageState extends State<StyleSourcesTypePage> {
  StyleController? _style;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Source Type')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          setState(() => _labelCoordinates = !_labelCoordinates);
          // The tiles load again with the new setting.
          _style?.sources.invalidateTiles('grid');
        },
        label: Text(_labelCoordinates ? 'Show zoom' : 'Show coordinates'),
      ),
      body: MapLibreMap(
        options: const MapOptions(
          initCamera: CameraUpdate.position(
            zoom: 3,
            center: Geographic(lon: 9.17, lat: 47.68),
          ),
        ),
        onStyleLoaded: (style) async {
          _style = style;
          await style.sources.add(
            const PluginSource(id: 'grid', type: 'tile-grid'),
          );
          await style.layers.add(
            LineStyleLayer(
              id: 'grid-lines',
              sourceId: 'grid',
              color: const .literal(Color(0xFFE91E63)),
              width: const .literal(2),
            ),
          );
          await style.layers.add(
            SymbolStyleLayer(
              id: 'grid-labels',
              sourceId: 'grid',
              textField: Expression.get('label').asString(),
              textSize: const .literal(18),
              textColor: const .literal(Color(0xFFE91E63)),
              textHaloColor: const .literal(Color(0xFFFFFFFF)),
              textHaloWidth: const .literal(2),
            ),
          );
        },
      ),
    );
  }
}
