import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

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

  /// Adds [type], so that the sources of the style whose `type` is
  /// [SourceType.name] get their tiles from it.
  ///
  /// Fails with an [ArgumentError] if the name is empty, is a source type of
  /// the style spec or is taken, and with a [StateError] once the registry
  /// is built.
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
    if (type case RasterDemSourceType(encoding: RasterDemCustomEncoding())) {
      throw ArgumentError.value(
        type.encoding,
        'type',
        'A source type takes the mapbox or terrarium encoding',
      );
    }
    _sourceTypes[type.name] = type;
  }

  /// The source types that were added, in the order they were added.
  static Iterable<SourceType> get sourceTypes => _sourceTypes.values;

  /// The source type [name], or null if none was added with that name.
  static SourceType? sourceType(String name) => _sourceTypes[name];

  /// Whether the registry is built, after which no source type can be
  /// added.
  static bool get isBuilt => _built;

  /// Ends the registrations and returns the source types. Platforms call it
  /// when they build the registry, before the first map starts.
  static List<SourceType> build() {
    _built = true;
    return List.unmodifiable(_sourceTypes.values);
  }

  /// Forgets every source type and opens the registry again, for tests.
  @visibleForTesting
  static void reset() {
    _sourceTypes.clear();
    _built = false;
  }
}
