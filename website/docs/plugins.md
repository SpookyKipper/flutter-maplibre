---
icon: lucide/plug
description: 'Add layer types, expressions and projections to the map engine with plugins written in Rust.'
---

# Plugins

A plugin is compiled code that the map engine loads before the first map
starts. It adds layer types, expression functions or projections to every
map, and the engine calls it directly on its own threads, without a call
into Dart per frame or tile. Plugins are written in Rust with the plugin SDK
of [mln-rs](https://github.com/maplibre/mln-rs), the engine of the maps.

Plugins don't work on web.

## Use a plugin

A plugin comes in a package. Add it with `MapLibreRegistry.addPlugin`
before the first map starts, for example in `main`. Adding one later throws
a `StateError`.

```dart
void main() {
  MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
  runApp(const MyApp());
}
```

Then use what it adds, such as its style layers:

```dart
if (const DebugOverlaysPlugin().isAvailable) {
  style.layers.add(CollisionBoxesStyleLayer(id: 'collision-boxes'));
}
```

`isAvailable` is false where the app doesn't contain the plugin, such as on
web or when its package couldn't build it. The plugin loads when the first
map starts. One that fails to load, for example one built for another
version of the engine, is logged to [`MapLibreLog`](debugging.md), the maps
run without it, and `isAvailable` turns false. Without the plugin, the map
can't show its layers, so check `isAvailable` first.

| Package                                       | What it adds                                                                    |
|-----------------------------------------------|---------------------------------------------------------------------------------|
| [maplibre_debug](debugging.md#debug-overlays) | Collision boxes and tile boundaries layers, and the `tileDebugColor` expression |

## Build a plugin package

A plugin package holds a Rust crate and builds it in the app's build with a
[Dart build hook](https://dart.dev/tools/hooks). The app's developer needs
[rustup](https://rustup.rs); the hook can skip the build without it, as
`maplibre_debug` does, so that the app still builds without the
plugin. Flutter shows what a hook writes only when the hook fails, so a
skipped build is silent: say in the package's README that `isAvailable`
tells, and that installing rustup later needs a `flutter clean`. The first
build with rustup downloads the pinned Rust version, its targets and the
mln-rs sources.

1. Create the crate in `rust/`. It depends on `mln-rs-plugin` and
   `mln-rs-plugin-c` at the mln-rs revision of the `maplibre_native_ffi`
   version that `maplibre` uses, the `rev` in the
   [`Cargo.toml` of maplibre_debug](https://github.com/maplibre/flutter-maplibre/blob/main/packages/maplibre_debug/rust/Cargo.toml),
   and exports an entry function:

    ```toml
    [lib]
    crate-type = ["cdylib"]

    [dependencies]
    mln_plugin = { package = "mln-rs-plugin", git = "https://github.com/maplibre/mln-rs", rev = "<mln-rs revision>" }
    mln_plugin_c = { package = "mln-rs-plugin-c", git = "https://github.com/maplibre/mln-rs", rev = "<mln-rs revision>" }
    ```

    ```rust
    fn register(registrar: &mut mln_plugin_c::PluginRegistrar<'_>) -> mln_plugin::Result<()> {
        registrar.add_layer_plugin(MyLayerPlugin::new())
    }

    mln_plugin_c::export_plugin!(my_plugin_entry, register);
    ```

2. Pin the Rust version and list the targets in `rust/rust-toolchain.toml`,
   and build the crate in `hook/build.dart` with
   [native_toolchain_rust](https://pub.dev/packages/native_toolchain_rust):

    ```dart
    void main(List<String> args) async {
      await build(args, (input, output) async {
        await const RustBuilder(assetName: 'src/plugin_entry.dart')
            .run(input: input, output: output);
      });
    }
    ```

3. Declare the entry function in that library, and subclass
   `MapLibrePlugin` with its address. Import the library only where
   `dart:io` exists (a conditional import), and return null on web:

    ```dart
    @Native<Void Function()>(symbol: 'my_plugin_entry')
    external void _entry();

    int? pluginEntryPoint() {
      try {
        return Native.addressOf<NativeFunction<Void Function()>>(_entry).address;
      } on Object {
        return null; // The app was built without the library.
      }
    }

    final class MyPlugin extends MapLibrePlugin {
      const MyPlugin();

      @override
      String get name => 'my plugin';

      @override
      int? get entryPoint => pluginEntryPoint();

      @override
      Map<String, PluginLayerFactory> get layerTypes => const {
        'my-layer': MyStyleLayer.fromJson,
      };
    }
    ```

4. Give each layer type a class that extends `PluginStyleLayer`, with typed
   properties that call `property` and `setProperty`.

The [source of maplibre_debug](https://github.com/maplibre/flutter-maplibre/tree/main/packages/maplibre_debug)
shows all four steps. A plugin's source types can't be served from Rust yet;
serve them from Dart with a [source type](sources/source-types.md).
