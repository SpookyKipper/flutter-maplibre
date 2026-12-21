import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Adds the `tile-grid` source type of [SourceTypePage]. The registry is
/// built by the first map, so `main` calls it.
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

/// A source of a type that the app adds: Dart code makes the tile grid.
@immutable
class SourceTypePage extends StatefulWidget {
  const SourceTypePage({super.key});

  @override
  State<SourceTypePage> createState() => _SourceTypePageState();
}

class _SourceTypePageState extends State<SourceTypePage> {
  StyleController? _style;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'MapLibreRegistry.addSourceType adds a source type whose tiles come '
        'from Dart. A PluginSource of the type "tile-grid" draws the outline '
        'and the coordinates of each tile; invalidateTiles loads them again '
        'after a setting changes.',
      ),
      options: [
        OptionChoice(
          label: 'Tile labels',
          values: const {true: 'Coordinates', false: 'Zoom level'},
          selected: _labelCoordinates,
          onChanged: (value) {
            setState(() => _labelCoordinates = value);
            // The tiles load again with the new setting.
            _style?.sources.invalidateTiles('grid');
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 46.9, lat: -19),
            zoom: 4,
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
        children: const [SourceAttribution()],
      ),
    );
  }
}
