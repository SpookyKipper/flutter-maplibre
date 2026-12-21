import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:material_ui/material_ui.dart';

/// A style of a [TileSchema].
@immutable
class SchemaStyle {
  const SchemaStyle(this.name, this.style, {this.provider});

  final String name;
  final MapStyle style;

  /// Who hosts the tiles, if not the one of the schema.
  final String? provider;
}

/// A tile schema: which layers and attributes the vector tiles hold, and
/// the styles made for it. A style works with every tile source of its
/// schema.
@immutable
class TileSchema {
  const TileSchema({
    required this.name,
    required this.description,
    required this.styles,
  });

  final String name;
  final String description;
  final List<SchemaStyle> styles;
}

/// The styles of the map styles page, by tile schema.
const tileSchemas = [
  TileSchema(
    name: 'OpenMapTiles',
    description:
        'The most widely used schema. OpenFreeMap hosts it without a key; '
        'MapTiler and Stadia Maps need one.',
    styles: [
      SchemaStyle('Liberty', ExampleData.liberty, provider: 'OpenFreeMap'),
      SchemaStyle(
        'Bright',
        MapStyle.url('https://tiles.openfreemap.org/styles/bright'),
        provider: 'OpenFreeMap',
      ),
      SchemaStyle('Positron', ExampleData.positron, provider: 'OpenFreeMap'),
      SchemaStyle('Dark', ExampleData.dark, provider: 'OpenFreeMap'),
      SchemaStyle(
        'Fiord',
        MapStyle.url('https://tiles.openfreemap.org/styles/fiord'),
        provider: 'OpenFreeMap',
      ),
      SchemaStyle(
        'Streets',
        MapStyle.url(
          'https://api.maptiler.com/maps/streets-v2/style.json?key=$_maptilerKey',
        ),
        provider: 'MapTiler',
      ),
      SchemaStyle(
        'Alidade Smooth',
        MapStyle.url(
          'https://tiles.stadiamaps.com/styles/alidade_smooth.json?api_key=$_stadiamapsKey',
        ),
        provider: 'Stadia Maps',
      ),
      SchemaStyle(
        'Alidade Smooth Dark',
        MapStyle.url(
          'https://tiles.stadiamaps.com/styles/alidade_smooth_dark.json?api_key=$_stadiamapsKey',
        ),
        provider: 'Stadia Maps',
      ),
    ],
  ),
  TileSchema(
    name: 'Shortbread',
    description:
        'A lean, open schema of OpenStreetMap data. VersaTiles hosts it '
        'without a key.',
    styles: [
      SchemaStyle(
        'Colorful',
        MapStyle.url(
          'https://tiles.versatiles.org/assets/styles/colorful/style.json',
        ),
        provider: 'VersaTiles',
      ),
      SchemaStyle(
        'Graybeard',
        MapStyle.url(
          'https://tiles.versatiles.org/assets/styles/graybeard/style.json',
        ),
        provider: 'VersaTiles',
      ),
      SchemaStyle(
        'Eclipse',
        MapStyle.url(
          'https://tiles.versatiles.org/assets/styles/eclipse/style.json',
        ),
        provider: 'VersaTiles',
      ),
      SchemaStyle(
        'Neutrino',
        MapStyle.url(
          'https://tiles.versatiles.org/assets/styles/neutrino/style.json',
        ),
        provider: 'VersaTiles',
      ),
    ],
  ),
  TileSchema(
    name: 'Protomaps',
    description:
        'The schema of the Protomaps basemap, also as a single PMTiles '
        'file. The hosted tiles need a key.',
    styles: [
      SchemaStyle(
        'Light',
        MapStyle.url(
          'https://api.protomaps.com/styles/v2/light.json?key=$_protomapsKey',
        ),
      ),
      SchemaStyle(
        'Dark',
        MapStyle.url(
          'https://api.protomaps.com/styles/v2/dark.json?key=$_protomapsKey',
        ),
      ),
      SchemaStyle(
        'White',
        MapStyle.url(
          'https://api.protomaps.com/styles/v2/white.json?key=$_protomapsKey',
        ),
      ),
      SchemaStyle(
        'Light from PMTiles',
        MapStyle.asset('assets/styles/protomaps-light.json'),
      ),
    ],
  ),
  TileSchema(
    name: 'MapLibre demo tiles',
    description: 'Country outlines and debug tiles for tests and demos.',
    styles: [
      SchemaStyle('World', MapStyle.demo),
      SchemaStyle(
        'Debug',
        MapStyle.url('https://demotiles.maplibre.org/debug-tiles/style.json'),
      ),
      SchemaStyle('Countries', MapStyle.json(_countries)),
    ],
  ),
  TileSchema(
    name: 'Raster imagery',
    description: 'Satellite images instead of vector tiles, by Mapterhorn.',
    styles: [SchemaStyle('Satellite', ExampleData.satellite)],
  ),
];

/// A style of its own in JSON.
const _countries = '''
{
  "version": 8,
  "name": "MapLibre",
  "center": [17.65431710431244, 32.954120326746775],
  "zoom": 0.8619833357855968,
  "bearing": 0,
  "pitch": 0,
  "sources": {
    "maplibre": {
      "url": "https://demotiles.maplibre.org/tiles/tiles.json",
      "type": "vector"
    }
  },
  "glyphs": "https://demotiles.maplibre.org/font/{fontstack}/{range}.pbf",
  "layers": [
    {
      "id": "background",
      "type": "background",
      "maxzoom": 24,
      "filter": ["all"],
      "paint": {"background-color": "#D8F2FF"}
    },
    {
      "id": "countries-fill",
      "type": "fill",
      "source": "maplibre",
      "source-layer": "countries",
      "maxzoom": 24,
      "filter": ["all"],
      "paint": {"fill-color": "#FFFFFF"}
    },
    {
      "id": "countries-boundary",
      "type": "line",
      "source": "maplibre",
      "source-layer": "countries",
      "maxzoom": 24,
      "layout": {
        "line-cap": "round",
        "line-join": "round",
        "visibility": "visible"
      },
      "paint": {
        "line-color": "#198EC8",
        "line-width": {"stops": [[1, 1], [6, 2], [14, 6], [22, 12]]},
        "line-opacity": {"stops": [[3, 0.5], [6, 1]]}
      }
    }
  ],
  "id": "43f36e14-e3f5-43c1-84c0-50a9c80dc5c7"
}
''';

/// **Use your own key for your project!**
/// This key will be rotated occasionally.
///
/// https://cloud.maptiler.com/account/keys/
const _maptilerKey = 'OPCgnZ51sHETbEQ4wnkd';

/// **Use your own key for your project!**
/// This key will be rotated occasionally.
///
/// https://protomaps.com/account
const _protomapsKey = 'a6f9aebb3965458c';

/// **Use your own key for your project!**
/// This key will be rotated occasionally.
///
/// https://client.stadiamaps.com/dashboard
const _stadiamapsKey = '0d5e614b-aaf7-4bfd-9bf3-1f7c3062248e';
