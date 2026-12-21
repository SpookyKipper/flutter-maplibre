import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/src/layers.dart';
import 'package:maplibre_debug/src/plugin_entry_web.dart'
    if (dart.library.io) 'package:maplibre_debug/src/plugin_entry.dart';

/// The debug overlay plugins of mln-rs: the [CollisionBoxesStyleLayer] and
/// [TileBoundariesStyleLayer] layer types and the [tileDebugColor]
/// expression.
///
/// Add it before the first map starts, then add its layers to a style when
/// [isAvailable]:
///
/// ```dart
/// void main() {
///   MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
///   runApp(const MyApp());
/// }
///
/// // Later, in onStyleLoaded:
/// if (const DebugOverlaysPlugin().isAvailable) {
///   style.layers.add(CollisionBoxesStyleLayer(id: 'collision-boxes'));
/// }
/// ```
///
/// The build hook of this package builds the plugin from Rust source, so it
/// is available only in apps built on a computer with
/// [rustup](https://rustup.rs). It is not available on web.
final class DebugOverlaysPlugin extends MapLibrePlugin {
  /// Creates the plugin. All instances are equal.
  const DebugOverlaysPlugin();

  static final int? _entryPoint = pluginEntryPoint();

  @override
  String get name => 'debug overlays';

  @override
  int? get entryPoint => _entryPoint;

  @override
  Map<String, PluginLayerFactory> get layerTypes => const {
    CollisionBoxesStyleLayer.layerType: CollisionBoxesStyleLayer.fromJson,
    TileBoundariesStyleLayer.layerType: TileBoundariesStyleLayer.fromJson,
  };

  @override
  bool operator ==(Object other) => other is DebugOverlaysPlugin;

  @override
  int get hashCode => (DebugOverlaysPlugin).hashCode;
}
