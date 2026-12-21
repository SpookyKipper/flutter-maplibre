part of 'source.dart';

/// The source types and engine plugins of every map, in addition to what
/// the style spec defines.
///
/// The registry is built once, when the first map or [OfflineManager]
/// starts, and every map uses it. Add source types and plugins before that,
/// for example in `main`:
///
/// ```dart
/// void main() {
///   MapLibreRegistry.addSourceType(
///     SourceType.geometry(name: 'tile-grid', fetchTile: fetchGridTile),
///   );
///   MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
///   runApp(const MyApp());
/// }
/// ```
///
/// Registrations last as long as the app process. A hot restart builds the
/// registry again from what `main` adds; a native plugin library stays
/// loaded.
///
/// {@category Style}
/// {@subCategory Style Sources}
abstract final class MapLibreRegistry {
  static final _sourceTypes = <String, SourceType>{};
  static final _plugins = <MapLibrePlugin>[];
  static final _layerTypes = <String, PluginLayerFactory>{};
  static final _failedPlugins = <MapLibrePlugin>{};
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

  /// Adds the engine [plugin], so that every map has its layer types,
  /// expressions and projections.
  ///
  /// A plugin that is not [MapLibrePlugin.isAvailable] on this platform is
  /// skipped; its layers are left out of the style, so check
  /// [MapLibrePlugin.isAvailable] before adding them. A plugin that fails to
  /// load is logged to [MapLibreLog] and skipped too.
  ///
  /// Fails with an [ArgumentError] if [plugin] was added already or one of
  /// its [MapLibrePlugin.layerTypes] is taken, and with a [StateError] once
  /// the registry is built.
  static void addPlugin(MapLibrePlugin plugin) {
    if (_built) {
      throw StateError(
        'The plugin "${plugin.name}" was added after the first map started. '
        'Add plugins before, for example in main().',
      );
    }
    if (_plugins.contains(plugin)) {
      throw ArgumentError.value(plugin.name, 'plugin', 'Added already');
    }
    for (final type in plugin.layerTypes.keys) {
      if (_layerTypes.containsKey(type)) {
        throw ArgumentError.value(
          type,
          'plugin',
          'The layer type of "${plugin.name}" is taken',
        );
      }
    }
    _plugins.add(plugin);
    _layerTypes.addAll(plugin.layerTypes);
  }
}

/// What a platform needs of [MapLibreRegistry] to load its plugins and to
/// serve the tiles of its source types. Apps don't use it, and
/// `package:maplibre` doesn't export it.
///
/// {@category Style}
/// {@subCategory Style Sources}
abstract final class PlatformRegistry {
  /// The source types that were added, in the order they were added.
  static Iterable<SourceType> get sourceTypes =>
      MapLibreRegistry._sourceTypes.values;

  /// The source type [name], or null if none was added with that name.
  static SourceType? sourceType(String name) =>
      MapLibreRegistry._sourceTypes[name];

  /// The plugins that were added, in the order they were added.
  static List<MapLibrePlugin> get plugins =>
      List.unmodifiable(MapLibreRegistry._plugins);

  /// The class of the layer [type] that a plugin adds, or null.
  static PluginLayerFactory? layerType(String type) =>
      MapLibreRegistry._layerTypes[type];

  /// Records that [plugin] failed to load, so that its
  /// [MapLibrePlugin.isAvailable] is false from then on.
  static void markFailed(MapLibrePlugin plugin) =>
      MapLibreRegistry._failedPlugins.add(plugin);

  /// Whether [plugin] failed to load, see [markFailed].
  static bool hasFailed(MapLibrePlugin plugin) =>
      MapLibreRegistry._failedPlugins.contains(plugin);

  /// Whether the registry is built, after which no source type or plugin
  /// can be added.
  static bool get isBuilt => MapLibreRegistry._built;

  /// Ends the registrations and returns the source types; [plugins] stays
  /// the same from then on. Platforms call it when they build the registry,
  /// before the first map starts.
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

  /// Forgets every source type and plugin and opens the registry again, for
  /// tests.
  @visibleForTesting
  static void reset() {
    MapLibreRegistry._sourceTypes.clear();
    MapLibreRegistry._plugins.clear();
    MapLibreRegistry._layerTypes.clear();
    MapLibreRegistry._failedPlugins.clear();
    MapLibreRegistry._built = false;
  }
}
