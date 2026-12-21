import 'package:maplibre/maplibre.dart';

/// Styles and data without an API key, shared by the examples.
abstract final class ExampleData {
  /// The URL of [liberty], e.g. for an offline region.
  static const libertyUrl = 'https://tiles.openfreemap.org/styles/liberty';
  static const liberty = MapStyle.url(libertyUrl);
  static const positron = MapStyle.url(
    'https://tiles.openfreemap.org/styles/positron',
  );
  static const dark = MapStyle.url('https://tiles.openfreemap.org/styles/dark');

  /// Mapterhorn's satellite imagery, with the glyphs of OpenFreeMap for
  /// labels in [font].
  static const satellite = MapStyle.json('''
{
  "version": 8,
  "glyphs": "https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf",
  "sources": {
    "imagery": {
      "type": "raster",
      "tiles": ["$imageryTiles"],
      "tileSize": 512,
      "maxzoom": $imageryMaxZoom,
      "attribution": "$imageryAttribution"
    }
  },
  "layers": [{"id": "imagery", "type": "raster", "source": "imagery"}]
}
''');

  /// The tiles of Mapterhorn's satellite imagery.
  static const imageryTiles =
      'https://tiles.mapterhorn.com/imagery/{z}/{x}/{y}.webp';

  /// The highest zoom level of Mapterhorn's imagery. Its TileJSON doesn't
  /// state it, and deeper tiles don't exist, so the map shows the tiles of
  /// this level enlarged when zoomed in further.
  static const imageryMaxZoom = 13;

  static const imageryAttribution =
      "<a href='https://mapterhorn.com/attribution'>© Mapterhorn</a>";

  /// Mapterhorn's satellite imagery, to add to another style.
  static RasterSource imagery([String id = 'imagery']) => RasterSource.tiles(
    id: id,
    tiles: [imageryTiles],
    maxZoom: imageryMaxZoom.toDouble(),
    attribution: imageryAttribution,
  );

  /// The font of the glyphs of the OpenFreeMap styles and [satellite].
  static const font = ['Noto Sans Regular'];

  /// The OpenMapTiles vector tiles of the OpenFreeMap styles, e.g. for the
  /// buildings on a style without them.
  static const openMapTiles = 'https://tiles.openfreemap.org/planet';

  /// The outlines of the US states, with their name in `STATE_NAME`.
  static const usStates =
      'https://maplibre.org/maplibre-gl-js/docs/assets/us_states.geojson';

  /// The countries of Natural Earth at 1:110m.
  static const countries =
      'https://cdn.jsdelivr.net/gh/nvkelso/natural-earth-vector@v5.1.2/'
      'geojson/ne_110m_admin_0_countries.geojson';

  /// A month of earthquakes, with their magnitude in `mag`.
  static const earthquakes =
      'https://maplibre.org/maplibre-gl-js/docs/assets/earthquakes.geojson';

  /// Elevation of Mapterhorn, in the Terrarium encoding, which its TileJSON
  /// doesn't state.
  static RasterDemSource terrain([String id = terrainId]) =>
      RasterDemSource.url(
        id: id,
        url: 'https://tiles.mapterhorn.com/tilejson.json',
        encoding: const RasterDemTerrariumEncoding(),
      );

  /// The default id of [terrain].
  static const terrainId = 'terrain';
}
