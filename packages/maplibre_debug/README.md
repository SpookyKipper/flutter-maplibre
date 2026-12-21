# maplibre_debug

Draws the collision boxes of labels and the tile boundaries of sources on a
[maplibre](https://pub.dev/packages/maplibre) map, with the debug overlay
plugins of [mln-rs](https://github.com/maplibre/mln-rs).

```dart
void main() {
  MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
  runApp(const MyApp());
}

// In onStyleLoaded:
if (const DebugOverlaysPlugin().isAvailable) {
  style.layers.add(CollisionBoxesStyleLayer(id: 'collision-boxes'));
  style.layers.add(
    TileBoundariesStyleLayer(id: 'tile-boundaries', sourceId: 'openmaptiles'),
  );
}
```

The build hook builds the plugin from the Rust crate in `rust/` when the app
builds, which needs [rustup](https://rustup.rs) on the computer that builds
the app. The first build downloads the Rust version and targets that
`rust/rust-toolchain.toml` names and the mln-rs sources, and takes a few
minutes; later builds reuse them. Without rustup, or if the Rust build
fails, the app builds without the plugin and
`DebugOverlaysPlugin.isAvailable` is false. Flutter shows no message for
this, so check `isAvailable`. After installing rustup, run `flutter clean`
once so that the hook runs again. The plugin is not available on web. See [Plugins](https://maplibre.org/flutter-maplibre/docs/plugins/) and
[Debugging](https://maplibre.org/flutter-maplibre/docs/debugging/#debug-overlays).
