part of 'source.dart';

/// Answers the tile [request] of a [SourceType]. It may be asynchronous.
///
/// Return [TileResponse.empty] for a tile without data. An error that it
/// throws fails the tile, and the map asks again when it reloads the source.
///
/// {@category Style}
/// {@subCategory Style Sources}
typedef TileProvider = FutureOr<TileResponse> Function(TileRequest request);

/// A source type whose tiles Dart serves, one call of [fetchTile] per tile.
///
/// Register it with [MapLibreRegistry.addSourceType] before the first map
/// starts. A source of the style whose `type` is [name], such as a
/// [PluginSource], then asks [fetchTile] for every tile that the map shows.
///
/// ```dart
/// MapLibreRegistry.addSourceType(
///   SourceType.geometry(
///     name: 'tile-grid',
///     fetchTile: (request) => .geoJson(.json(gridOf(request.bounds))),
///   ),
/// );
/// ```
///
/// Every tile goes through the UI isolate, so keep [fetchTile] quick, or move
/// heavy work to another isolate.
///
/// {@category Style}
/// {@subCategory Style Sources}
sealed class SourceType {
  const SourceType._({
    required this.name,
    required this.fetchTile,
    this.minZoom = 0,
    this.maxZoom = 22,
    this.tileSize = 512,
    this.scheme = TileScheme.xyz,
    this.bounds,
    this.attribution,
  });

  /// A source type of geometry tiles, answered with GeoJSON, Mapbox Vector
  /// Tiles or MapLibre Tiles. Its sources work with every layer that a
  /// GeoJSON or vector source works with, and with feature queries.
  ///
  /// [buffer] and [tolerance] are the defaults for tiles of GeoJSON, as on a
  /// [GeoJsonSource]; [clip] cuts the geometry of a GeoJSON tile at the edge
  /// of its buffer, and [wrap] repeats it across the antimeridian.
  const factory SourceType.geometry({
    required String name,
    required TileProvider fetchTile,
    double minZoom,
    double maxZoom,
    int tileSize,
    TileScheme scheme,
    GeoBox? bounds,
    String? attribution,
    int buffer,
    double tolerance,
    bool clip,
    bool wrap,
  }) = GeometrySourceType;

  /// A source type of raster tiles, answered with encoded images (PNG, JPEG
  /// or WebP) for a [RasterStyleLayer].
  const factory SourceType.raster({
    required String name,
    required TileProvider fetchTile,
    double minZoom,
    double maxZoom,
    int tileSize,
    TileScheme scheme,
    GeoBox? bounds,
    String? attribution,
  }) = RasterSourceType;

  /// A source type of elevation tiles, answered with encoded images in the
  /// [encoding], for hillshade, terrain and color relief.
  ///
  /// [encoding] is [RasterDemMapboxEncoding] or [RasterDemTerrariumEncoding].
  const factory SourceType.rasterDem({
    required String name,
    required TileProvider fetchTile,
    double minZoom,
    double maxZoom,
    int tileSize,
    TileScheme scheme,
    GeoBox? bounds,
    String? attribution,
    RasterDemEncoding encoding,
  }) = RasterDemSourceType;

  /// The `type` of the sources of this type in the style, such as
  /// `tile-grid`. It must not be the type of a source of the style spec.
  final String name;

  /// Answers the tile requests of the sources of this type.
  final TileProvider fetchTile;

  /// The lowest zoom level with tiles, unless a source sets `minzoom`.
  ///
  /// Defaults to 0.
  final double minZoom;

  /// The highest zoom level with tiles, unless a source sets `maxzoom`. The
  /// map scales the tiles of this zoom level beyond it.
  ///
  /// Defaults to 22.
  final double maxZoom;

  /// The size of a tile in pixels, a power of two, unless a source sets
  /// `tileSize`.
  ///
  /// Defaults to 512.
  final int tileSize;

  /// The direction of the tile rows, unless a source sets `scheme`.
  ///
  /// Defaults to [TileScheme.xyz].
  final TileScheme scheme;

  /// The area with tiles, unless a source sets `bounds`. The map requests no
  /// tiles outside of it. Null for the whole world.
  final GeoBox? bounds;

  /// The attribution of the sources, unless a source sets `attribution`.
  final String? attribution;

  /// Runs [fetchTile] for [request] and checks that its answer fits this
  /// kind of source type. Platforms call it.
  ///
  /// Throws what [fetchTile] throws, and an [ArgumentError] for an answer
  /// that this kind of source can't show, such as an image for a geometry
  /// source.
  Future<TileResponse> loadTile(TileRequest request) async {
    final response = await fetchTile(request);
    final fits = switch (response) {
      TileResponseEmpty() || TileResponseMissing() => true,
      TileResponseImage() => this is! GeometrySourceType,
      _ => this is GeometrySourceType,
    };
    if (!fits) {
      throw ArgumentError(
        'The source type "$name" answered with a ${response.runtimeType}, '
        "which its kind of source can't show",
      );
    }
    return response;
  }
}

/// A [SourceType] of geometry tiles, see [SourceType.geometry].
///
/// {@category Style}
/// {@subCategory Style Sources}
final class GeometrySourceType extends SourceType {
  /// Creates a [SourceType] of geometry tiles.
  const GeometrySourceType({
    required super.name,
    required super.fetchTile,
    super.minZoom,
    super.maxZoom,
    super.tileSize,
    super.scheme,
    super.bounds,
    super.attribution,
    this.buffer = 128,
    this.tolerance = 0.375,
    this.clip = false,
    this.wrap = false,
  }) : super._();

  /// The width of the margin of a GeoJSON tile in pixels, in which the tile
  /// keeps the geometry of its neighbours, unless a source sets `buffer`.
  ///
  /// Defaults to 128.
  final int buffer;

  /// How much GeoJSON geometry is simplified, in pixels, unless a source
  /// sets `tolerance`.
  ///
  /// Defaults to 0.375.
  final double tolerance;

  /// Whether the geometry of a GeoJSON tile is cut at the edge of its
  /// margin, unless a source sets `clip`.
  ///
  /// Defaults to false.
  final bool clip;

  /// Whether the geometry of a GeoJSON tile repeats across the
  /// antimeridian, unless a source sets `wrap`.
  ///
  /// Defaults to false.
  final bool wrap;
}

/// A [SourceType] of raster tiles, see [SourceType.raster].
///
/// {@category Style}
/// {@subCategory Style Sources}
final class RasterSourceType extends SourceType {
  /// Creates a [SourceType] of raster tiles.
  const RasterSourceType({
    required super.name,
    required super.fetchTile,
    super.minZoom,
    super.maxZoom,
    super.tileSize,
    super.scheme,
    super.bounds,
    super.attribution,
  }) : super._();
}

/// A [SourceType] of elevation tiles, see [SourceType.rasterDem].
///
/// {@category Style}
/// {@subCategory Style Sources}
final class RasterDemSourceType extends SourceType {
  /// Creates a [SourceType] of elevation tiles.
  const RasterDemSourceType({
    required super.name,
    required super.fetchTile,
    super.minZoom,
    super.maxZoom,
    super.tileSize,
    super.scheme,
    super.bounds,
    super.attribution,
    this.encoding = const RasterDemMapboxEncoding(),
  }) : super._();

  /// How the images encode the elevation, unless a source sets `encoding`:
  /// [RasterDemMapboxEncoding] or [RasterDemTerrariumEncoding].
  ///
  /// Defaults to [RasterDemMapboxEncoding].
  final RasterDemEncoding encoding;
}

/// The position of a tile in the tile grid of a source.
///
/// {@category Style}
/// {@subCategory Style Sources}
@immutable
final class TileCoordinates {
  /// Creates the coordinates of the tile [x], [y] at zoom level [z].
  const TileCoordinates({required this.z, required this.x, required this.y});

  /// The zoom level.
  final int z;

  /// The column, from west to east.
  final int x;

  /// The row, from north to south in the [TileScheme.xyz] scheme, and from
  /// south to north in the [TileScheme.tms] scheme.
  final int y;

  /// The area that the tile covers in Web Mercator, for a source of
  /// [scheme].
  GeoBox bounds({TileScheme scheme = TileScheme.xyz}) {
    final n = 1 << z;
    final row = scheme == TileScheme.tms ? n - 1 - y : y;
    double lat(int row) {
      final mercator = math.pi * (1 - 2 * row / n);
      return math.atan((math.exp(mercator) - math.exp(-mercator)) / 2) *
          180 /
          math.pi;
    }

    return GeoBox(
      west: x / n * 360 - 180,
      south: lat(row + 1),
      east: (x + 1) / n * 360 - 180,
      north: lat(row),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TileCoordinates && other.z == z && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(z, x, y);

  @override
  String toString() => 'TileCoordinates($z/$x/$y)';
}

/// A tile that the map asks a [SourceType] for.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileRequest {
  /// Creates a request for [tile] of the source [sourceId]. Platforms create
  /// requests.
  TileRequest({
    required this.sourceId,
    required this.options,
    required this.tile,
    this.scheme = TileScheme.xyz,
  });

  /// The id of the source in the style.
  final String sourceId;

  /// The JSON of the source in the style, such as the
  /// [PluginSource.options] it was added with, and its `type`.
  ///
  /// Use it for the settings of one source, such as the URL of a file to
  /// read the tiles from.
  final Map<String, Object?> options;

  /// The position of the tile, in the [scheme] of the source.
  final TileCoordinates tile;

  /// The direction of the tile rows of the source.
  final TileScheme scheme;

  /// The area that the tile covers.
  GeoBox get bounds => tile.bounds(scheme: scheme);

  /// Whether the map no longer needs the tile, for example because the
  /// camera moved away. A [TileProvider] can check it to stop early; its
  /// answer is dropped anyway.
  bool get isCancelled => _cancelled;
  var _cancelled = false;

  /// Marks the request as no longer needed. Platforms call it when the map
  /// cancels the tile.
  void markCancelled() => _cancelled = true;

  @override
  String toString() => 'TileRequest($sourceId, ${tile.z}/${tile.x}/${tile.y})';
}

/// The answer of a [TileProvider] to a [TileRequest].
///
/// {@category Style}
/// {@subCategory Style Sources}
sealed class TileResponse {
  const TileResponse();

  /// The features of a tile of a [SourceType.geometry], as GeoJSON in the
  /// coordinates of the map. The map cuts them to the tile.
  const factory TileResponse.geoJson(GeoJsonData data) = TileResponseGeoJson;

  /// A Mapbox Vector Tile of a [SourceType.geometry]. Layers read its layers
  /// with their `sourceLayer`.
  const factory TileResponse.mvt(Uint8List bytes) = TileResponseMvt;

  /// A MapLibre Tile of a [SourceType.geometry].
  const factory TileResponse.mlt(Uint8List bytes) = TileResponseMlt;

  /// An encoded image (PNG, JPEG or WebP) of a [SourceType.raster] or
  /// [SourceType.rasterDem].
  const factory TileResponse.image(Uint8List bytes) = TileResponseImage;

  /// A tile without data, for any source type.
  const factory TileResponse.empty() = TileResponseEmpty;

  /// No tile at this position, for any source type: the map shows a tile of
  /// a lower zoom level in its place, as for a sparse tileset.
  const factory TileResponse.missing() = TileResponseMissing;
}

/// A [TileResponse] of GeoJSON.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseGeoJson extends TileResponse {
  /// Creates a [TileResponse] of [data].
  const TileResponseGeoJson(this.data);

  /// The features of the tile.
  final GeoJsonData data;
}

/// A [TileResponse] of a Mapbox Vector Tile.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseMvt extends TileResponse {
  /// Creates a [TileResponse] of the Mapbox Vector Tile [bytes].
  const TileResponseMvt(this.bytes);

  /// The encoded tile.
  final Uint8List bytes;
}

/// A [TileResponse] of a MapLibre Tile.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseMlt extends TileResponse {
  /// Creates a [TileResponse] of the MapLibre Tile [bytes].
  const TileResponseMlt(this.bytes);

  /// The encoded tile.
  final Uint8List bytes;
}

/// A [TileResponse] of an encoded image.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseImage extends TileResponse {
  /// Creates a [TileResponse] of the encoded image [bytes].
  const TileResponseImage(this.bytes);

  /// The PNG, JPEG or WebP image.
  final Uint8List bytes;
}

/// A [TileResponse] of a tile without data.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseEmpty extends TileResponse {
  /// Creates an empty [TileResponse].
  const TileResponseEmpty();
}

/// A [TileResponse] for a position without a tile.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class TileResponseMissing extends TileResponse {
  /// Creates a missing [TileResponse].
  const TileResponseMissing();
}

/// A source of a [SourceType] that the app registered with
/// [MapLibreRegistry.addSourceType].
///
/// ```dart
/// await style.sources.add(
///   const PluginSource(id: 'grid', type: 'tile-grid', options: {'step': 2}),
/// );
/// ```
///
/// {@category Style}
/// {@subCategory Style Sources}
final class PluginSource extends Source {
  /// Creates a source of the source type [type].
  const PluginSource({
    required super.id,
    required this.type,
    this.options = const {},
  });

  /// The [SourceType.name] of the source type.
  final String type;

  /// The other members of the source JSON, which the [TileProvider] reads
  /// from [TileRequest.options]. The members of the style spec, such as
  /// `minzoom`, `maxzoom`, `tileSize`, `scheme`, `bounds` and `attribution`,
  /// replace the defaults of the source type.
  final Map<String, Object?> options;

  @override
  Map<String, Object?> toJson() => {...options, 'type': type};
}

/// The tiles of a [PluginSource] that [StyleSources.invalidateTiles] makes
/// the source load again.
///
/// {@category Style}
/// {@subCategory Style Sources}
sealed class SourceTileSelection {
  const SourceTileSelection();

  /// Every tile of the source, also the ones the map keeps for later.
  const factory SourceTileSelection.all() = SourceTileSelectionAll;

  /// The tile at [tile], in the scheme of the source.
  const factory SourceTileSelection.tile(TileCoordinates tile) =
      SourceTileSelectionTile;

  /// The tiles that intersect [region].
  const factory SourceTileSelection.region(GeoBox region) =
      SourceTileSelectionRegion;
}

/// A [SourceTileSelection] of every tile.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class SourceTileSelectionAll extends SourceTileSelection {
  /// Selects every tile.
  const SourceTileSelectionAll();
}

/// A [SourceTileSelection] of one tile.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class SourceTileSelectionTile extends SourceTileSelection {
  /// Selects [tile].
  const SourceTileSelectionTile(this.tile);

  /// The position of the tile.
  final TileCoordinates tile;
}

/// A [SourceTileSelection] of the tiles in a region.
///
/// {@category Style}
/// {@subCategory Style Sources}
final class SourceTileSelectionRegion extends SourceTileSelection {
  /// Selects the tiles that intersect [region].
  const SourceTileSelectionRegion(this.region);

  /// The region.
  final GeoBox region;
}
