import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Vector tiles from a TileJSON URL, from a PMTiles archive, and raster
/// tiles from a URL template.
@immutable
class TileSourcesPage extends StatefulWidget {
  const TileSourcesPage({super.key});

  @override
  State<TileSourcesPage> createState() => _TileSourcesPageState();
}

enum _Kind { vector, pmtiles, raster }

class _TileSourcesPageState extends State<TileSourcesPage> {
  _Kind? _kind;

  @override
  Widget build(BuildContext context) {
    // ?source=pmtiles opens the page with that source.
    final kind = _kind ??=
        _Kind.values.asNameMap()[GoRouterState.of(context)
            .uri
            .queryParameters['source']] ??
        _Kind.vector;
    return ExampleScaffold(
      info: Text(switch (kind) {
        _Kind.vector =>
          'A vector source reads its tile URLs, zoom range and attribution '
              'from a TileJSON file. Fill, line and circle layers draw its '
              'countries and centroids.',
        _Kind.pmtiles =>
          'A pmtiles:// URL reads the tiles from one PMTiles archive with HTTP '
              'range requests, here Florence on a style of Protomaps. No tile '
              'server is needed.',
        _Kind.raster =>
          'A raster source fetches image tiles from a URL template with '
              '{z}, {x} and {y}.',
      }),
      options: [
        OptionChoice<_Kind>(
          label: 'Source',
          values: const {
            _Kind.vector: 'Vector (TileJSON)',
            _Kind.pmtiles: 'PMTiles',
            _Kind.raster: 'Raster tiles',
          },
          selected: kind,
          onChanged: (value) => setState(() => _kind = value),
        ),
      ],
      body: MapLibreMap(
        key: ValueKey(kind),
        options: switch (kind) {
          _Kind.vector => const MapOptions(
            style: ExampleData.positron,
            initCamera: CameraUpdate.position(
              zoom: 2.2,
              center: Geographic(lon: 100, lat: 40),
            ),
          ),
          _Kind.pmtiles => const MapOptions(
            style: MapStyle.asset('assets/styles/protomaps-light.json'),
            // The archive covers Florence only.
            maxBounds: GeoBox(
              west: 11.221144,
              east: 11.287543,
              south: 43.745121,
              north: 43.789306,
            ),
            initCamera: CameraUpdate.position(
              center: Geographic(lon: 11.254343, lat: 43.767213),
              zoom: 13,
            ),
          ),
          _Kind.raster => const MapOptions(
            style: MapStyle.json(_emptyStyle),
            initCamera: CameraUpdate.position(
              // The Nile delta.
              zoom: 8,
              center: Geographic(lon: 31.2, lat: 30.6),
            ),
          ),
        },
        onStyleLoaded: switch (kind) {
          _Kind.vector => _addVector,
          _Kind.pmtiles => null,
          _Kind.raster => _addRaster,
        },
        children: const [MapScalebar(), SourceAttribution(), MapCompass()],
      ),
    );
  }

  Future<void> _addVector(StyleController style) async {
    const sourceId = 'countries';
    await style.sources.add(
      const VectorSource.url(
        id: sourceId,
        url: 'https://demotiles.maplibre.org/tiles/tiles.json',
      ),
    );
    await style.layers.add(
      FillStyleLayer(
        id: 'country-fills',
        sourceId: sourceId,
        sourceLayerId: 'countries',
        color: const .literal(Color(0xFF95BEFA)),
        opacity: const .literal(0.5),
      ),
    );
    await style.layers.add(
      LineStyleLayer(
        id: 'country-borders',
        sourceId: sourceId,
        sourceLayerId: 'countries',
        color: const .literal(Color(0xFF285DAA)),
        width: const .literal(1.5),
      ),
    );
    await style.layers.add(
      CircleStyleLayer(
        id: 'country-centroids',
        sourceId: sourceId,
        sourceLayerId: 'centroids',
        radius: const .literal(5),
        color: const .literal(Color(0xFF285DAA)),
        strokeColor: const .literal(Color(0xFFFFFFFF)),
        strokeWidth: const .literal(2),
      ),
    );
  }

  Future<void> _addRaster(StyleController style) async {
    await style.sources.add(ExampleData.imagery('satellite'));
    await style.layers.add(
      RasterStyleLayer(id: 'satellite', sourceId: 'satellite'),
    );
  }
}

/// A style without sources and layers, which the page fills.
const _emptyStyle = '{"version": 8, "sources": {}, "layers": []}';
