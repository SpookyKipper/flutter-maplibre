part of 'source.dart';

/// The source types of every map, in addition to those of the style spec.
///
/// The registry is built once, when the first map or [OfflineManager]
/// starts, and every map uses it. Add the source types before that, for
/// example in `main`:
///
/// ```dart
/// void main() {
///   MapLibreRegistry.addSourceType(
///     SourceType.geometry(name: 'tile-grid', fetchTile: fetchGridTile),
///   );
///   runApp(const MyApp());
/// }
/// ```
///
/// Registrations last as long as the app process. A hot restart builds the
/// registry again from the source types that `main` adds.
///
/// {@category Style}
/// {@subCategory Style Sources}
abstract final class MapLibreRegistry {
  static final _sourceTypes = <String, SourceType>{};
  static var _built = false;

  /// The source types of the style spec, which a [SourceType] can't
  /// replace.
  static const _specTypes = {
    'vector',
    'raster',
    'raster-dem',
    'geojson',
    'image',
    'video',
  };

  /// The largest zoom level of a [SourceType].
  static const _maxZoom = 32;

  /// The largest [SourceType.tileSize].
  static const _maxTileSize = 8192;

  /// Adds [type], so that the sources of the style whose `type` is
  /// [SourceType.name] get their tiles from it.
  ///
  /// Fails with an [ArgumentError] if the name is empty, is a source type of
  /// the style spec or is taken, if [SourceType.minZoom] or
  /// [SourceType.maxZoom] is outside of 0 to 32 or the minimum is above the
  /// maximum, or if [SourceType.tileSize] is not a power of two from 1 to
  /// 8192. Fails with a [StateError] once the registry is built.
  static void addSourceType(SourceType type) {
    if (_built) {
      throw StateError(
        'The source type "${type.name}" was added after the first map '
        'started. Add source types before, for example in main().',
      );
    }
    if (type.name.isEmpty) {
      throw ArgumentError.value(type.name, 'type', 'The name is empty');
    }
    if (_specTypes.contains(type.name)) {
      throw ArgumentError.value(
        type.name,
        'type',
        'The name is a source type of the style spec',
      );
    }
    if (_sourceTypes.containsKey(type.name)) {
      throw ArgumentError.value(type.name, 'type', 'The name is taken');
    }
    for (final (zoom, name) in [
      (type.minZoom, 'minZoom'),
      (type.maxZoom, 'maxZoom'),
    ]) {
      if (zoom < 0 || zoom > _maxZoom) {
        throw ArgumentError.value(
          zoom,
          'type',
          'The $name of "${type.name}" is outside of 0 to $_maxZoom',
        );
      }
    }
    if (type.minZoom > type.maxZoom) {
      throw ArgumentError.value(
        type.minZoom,
        'type',
        'The minZoom of "${type.name}" is above its maxZoom ${type.maxZoom}',
      );
    }
    final tileSize = type.tileSize;
    if (tileSize < 1 ||
        tileSize > _maxTileSize ||
        tileSize & (tileSize - 1) != 0) {
      throw ArgumentError.value(
        tileSize,
        'type',
        'The tileSize of "${type.name}" is not a power of two from 1 to '
            '$_maxTileSize',
      );
    }
    if (type case RasterDemSourceType(encoding: RasterDemCustomEncoding())) {
      throw ArgumentError.value(
        type.encoding,
        'type',
        'A source type takes the mapbox or terrarium encoding',
      );
    }
    _sourceTypes[type.name] = type;
  }
}

/// What a platform needs of [MapLibreRegistry] to serve the tiles of its
/// source types. Apps don't use it, and `package:maplibre` doesn't export
/// it.
///
/// {@category Style}
/// {@subCategory Style Sources}
abstract final class PlatformSourceTypes {
  /// The source types that were added, in the order they were added.
  static Iterable<SourceType> get sourceTypes =>
      MapLibreRegistry._sourceTypes.values;

  /// The source type [name], or null if none was added with that name.
  static SourceType? sourceType(String name) =>
      MapLibreRegistry._sourceTypes[name];

  /// Whether the registry is built, after which no source type can be
  /// added.
  static bool get isBuilt => MapLibreRegistry._built;

  /// Ends the registrations and returns the source types. Platforms call it
  /// when they build the registry, before the first map starts.
  static List<SourceType> build() {
    MapLibreRegistry._built = true;
    return List.unmodifiable(MapLibreRegistry._sourceTypes.values);
  }

  /// Runs the [SourceType.fetchTile] of [type] for [request] and checks that
  /// its answer fits this kind of source type.
  ///
  /// Throws what [SourceType.fetchTile] throws, and an [ArgumentError] for
  /// an answer that this kind of source can't show, such as an image for a
  /// geometry source.
  static Future<TileResponse> loadTile(
    SourceType type,
    TileRequest request,
  ) async {
    final response = await type.fetchTile(request);
    final fits = switch (response) {
      TileResponseEmpty() || TileResponseMissing() => true,
      TileResponseImage() => type is! GeometrySourceType,
      _ => type is GeometrySourceType,
    };
    if (!fits) {
      throw ArgumentError(
        'The source type "${type.name}" answered with a '
        "${response.runtimeType}, which its kind of source can't show",
      );
    }
    return response;
  }

  /// Marks [request] as possibly no longer needed, see
  /// [TileRequest.isCancelled].
  static void markCancelled(TileRequest request) => request._cancelled = true;

  /// Forgets every source type and opens the registry again, for tests.
  @visibleForTesting
  static void reset() {
    MapLibreRegistry._sourceTypes.clear();
    MapLibreRegistry._built = false;
  }
}
