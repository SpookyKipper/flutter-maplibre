import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Reads a style layer of a type that a [MapLibrePlugin] adds from its JSON.
///
/// {@category Style}
/// {@subCategory Plugins}
typedef PluginLayerFactory = PluginStyleLayer Function(
  Map<String, Object?> json,
);

/// An engine plugin: compiled code that the map engine loads before the
/// first map starts, and calls directly on its own threads afterwards.
///
/// A plugin adds layer types, expression functions or projections to every
/// map. It is a native library written with the plugin SDK of mln-rs, the
/// engine of every platform, which a plugin package builds and bundles with
/// a Dart build hook. Add it with [MapLibreRegistry.addPlugin] before the
/// first map starts, for example in `main`:
///
/// ```dart
/// void main() {
///   MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
///   runApp(const MyApp());
/// }
/// ```
///
/// Plugin packages subclass it. The app sees only their subclass, and
/// [isAvailable] tells it whether the plugin is in the app on this
/// platform.
///
/// {@category Style}
/// {@subCategory Plugins}
@immutable
abstract class MapLibrePlugin {
  /// Creates a plugin.
  const MapLibrePlugin();

  /// The name of the plugin in messages, such as `debug overlays`.
  String get name;

  /// The address of the plugin's entry function in this process, or null if
  /// the app doesn't contain the plugin on this platform.
  ///
  /// The entry function is the one that `export_plugin!` of the
  /// `mln-rs-plugin-c` crate exports. A plugin package declares it as an
  /// `@Native` function of its code asset and returns
  /// `Native.addressOf(entry).address`, or null if the asset is missing or
  /// on web, where no native library loads.
  int? get entryPoint;

  /// The configuration bytes that the entry function gets, if any.
  Uint8List? get config => null;

  /// The style layer classes of the layer types that the plugin adds, by
  /// the `type` of the layer in the style.
  ///
  /// [StyleController.layers] reads the layers of these types as these
  /// classes, so that `layers.get<T>` finds them. Without an entry, they
  /// are an [UnknownStyleLayer].
  Map<String, PluginLayerFactory> get layerTypes => const {};

  /// Whether the app contains the plugin on this platform and it loaded, so
  /// that its layer types, expressions and projections work.
  ///
  /// The plugin loads when the first map starts. If it fails to load, for
  /// example because it was built for another version of the engine, the
  /// map logs that to [MapLibreLog], runs without the plugin, and this turns
  /// false. Before the first map starts, it only tells whether the app
  /// contains the plugin.
  bool get isAvailable =>
      entryPoint != null && !PlatformRegistry.hasFailed(this);
}
