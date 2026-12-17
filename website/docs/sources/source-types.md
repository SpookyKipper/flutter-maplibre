---
title: 'Source Types'
description: 'Serve the tiles of a source from Dart, one call per tile.'
icon: lucide/puzzle
---

# Source Types

A source type serves the tiles of its sources from Dart: the map calls its
`fetchTile` for every tile it shows, and the function answers with GeoJSON,
a vector tile or an image. Use it for data that is too large for one
[GeoJSON source](geojson.md) or that is made per tile, such as grids, data
from a local database, or tiles read from a file in a format of your own.

| Source type            | Answers with                                     | Shown by                                   |
|------------------------|--------------------------------------------------|--------------------------------------------|
| `SourceType.geometry`  | `TileResponse.geoJson`, `.mvt` or `.mlt`          | Circle, fill, heatmap, line, symbol layers |
| `SourceType.raster`    | `TileResponse.image` (PNG, JPEG or WebP)          | Raster layer                               |
| `SourceType.rasterDem` | `TileResponse.image` of elevation                 | Hillshade and color relief layers, terrain |

Every kind also takes `TileResponse.empty()` for a tile without data and
`TileResponse.missing()` for a position without a tile, where the map shows
a tile of a lower zoom level.

## Register a source type

Source types belong to every map of the app. Add them with
`MapLibreRegistry.addSourceType` before the first map starts, for example in
`main`; adding one later throws a `StateError`. It throws an `ArgumentError`
for a source type that the map can't take: zoom levels go from 0 to 32, and
`tileSize` is a power of two from 1 to 8192.

```dart
void main() {
  MapLibreRegistry.addSourceType(
    SourceType.geometry(name: 'tile-grid', maxZoom: 14, fetchTile: _gridTile),
  );
  runApp(const MyApp());
}

/// The outline of the tile, with its coordinates as a label.
TileResponse _gridTile(TileRequest request) {
  final box = request.bounds;
  return .geoJson(
    .feature(
      Feature(
        geometry: LineString.from([
          Geographic(lon: box.west, lat: box.south),
          Geographic(lon: box.east, lat: box.south),
          Geographic(lon: box.east, lat: box.north),
          Geographic(lon: box.west, lat: box.north),
          Geographic(lon: box.west, lat: box.south),
        ]),
        properties: {
          'label': '${request.tile.z}/${request.tile.x}/${request.tile.y}',
        },
      ),
    ),
  );
}
```

`fetchTile` may be asynchronous. An error that it throws fails the tile, and
the map logs it to [`MapLibreLog`](../debugging.md). A request has the id of
the source, its JSON in the style (`options`), the tile coordinates and the
area that the tile covers (`bounds`). `isCancelled` turns true when the map
may no longer need the tile, so a slow provider can stop early. It is a hint:
a map that cancels a tile also marks the same tile of a source with the same
id on another map, so the answer still goes to the maps, and a map that no
longer needs the tile ignores it.

Every tile goes through the UI isolate, so keep `fetchTile` quick, or move
heavy work, such as decoding a large file, to another isolate.

## Add a source

A source whose `type` is the name of a source type gets its tiles from it.
Add it as a `PluginSource`, or write it in the style JSON:

```dart
onStyleLoaded: (style) async {
  await style.sources.add(
    const PluginSource(id: 'grid', type: 'tile-grid', options: {'step': 2}),
  );
  await style.layers.add(LineStyleLayer(id: 'grid', sourceId: 'grid'));
},
```

`options` holds the settings of one source, which the provider reads from
`TileRequest.options`. The members of the style spec in it, such as
`minzoom`, `maxzoom`, `tileSize`, `scheme`, `bounds` and `attribution`,
replace the defaults of the source type.

## Load tiles again

When the data behind a source changes, `invalidateTiles` makes the source
ask for its tiles again: every tile, one tile, or the tiles of a region.

```dart
await style.sources.invalidateTiles('grid');
await style.sources.invalidateTiles(
  'grid',
  tiles: const .tile(TileCoordinates(z: 3, x: 4, y: 2)),
);
await style.sources.invalidateTiles(
  'grid',
  tiles: const .region(GeoBox(west: 8, south: 47, east: 10, north: 48)),
);
```
