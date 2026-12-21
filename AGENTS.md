# AGENTS.md

Flutter MapLibre: a federated plugin in a Dart pub workspace.

Start here. This file says where the code is, how to check a change and
where each rule is written down. Every rule and decision lives in exactly
one place: read it there, change it there, and link to it instead of
repeating it.

## Where the rules are

Read the file for the area you change before you change it.

| Area                                                                | File                                                                                                   |
|---------------------------------------------------------------------|--------------------------------------------------------------------------------------------------------|
| Public API, dartdoc, docs wording, platform type conversions        | `website/docs/contributing/api-guidelines.md`                                                          |
| Packages, rendering through `Texture` only, plugin calls through ffigen and jnigen only, engines, threading, GPU | `.agents/decisions/architecture.md`                                           |
| The Windows, Linux, Android, or iOS and macOS plugin                | `.agents/decisions/windows.md`, `linux.md`, `android.md`, `apple.md`                                    |
| `MapLibreMap`, options, events, map children, camera, queries, network | `.agents/decisions/map-api.md`                                                                         |
| Sources, style layers, expressions, style images                    | `.agents/decisions/style-api.md`                                                                       |
| Annotation layers and their manager                                 | `.agents/decisions/annotations.md`                                                                     |
| Offline regions and the database                                    | `.agents/decisions/offline.md`                                                                         |
| User location                                                       | `.agents/decisions/user-location.md`                                                                   |
| Gestures (raw pointers to the mln-rs recognizer, `MapGestureDetector`) | `.agents/decisions/gestures.md`                                                                        |
| Unit and integration tests                                          | `.agents/decisions/tests.md`                                                                           |
| The example app: catalog, routes, layout, showcases, kiosk          | `.agents/decisions/examples.md`                                                                        |
| Build, code generation, CI, the docs site                           | `.agents/decisions/build-ci.md`                                                                        |
| What `maplibre_native_ffi` lacks, and the workarounds               | `.agents/decisions/ffi-gaps.md`                                                                        |

`website/docs/contributing/architecture.md` explains how the packages fit
together, with diagrams.

## Layout

- `packages/maplibre`: the app-facing package.
- `packages/maplibre_platform_interface`: the shared API that the platform
  packages implement, and `MapGestureHandlers` (`lib/src/gestures/`), what
  a platform's gesture detector reports.
  - `lib/src/layer/`: the annotation layers of `MapLibreMap.layers`;
    `annotation_manager.dart` with its parts `annotation_images.dart` and
    `annotation_drag.dart`, and the pure `annotation_placement.dart`.
  - `lib/src/style/`: `style_owner.dart`, `expressions/`, `layers/` (with
    `style_layers.g.dart`, generated from the style spec), `sources/` (with
    `FeatureRef` and the feature state of `style_sources.dart`;
    `source_registry.dart` with `MapLibreRegistry`, the source types and
    engine plugins of every map, and `PlatformRegistry`, its platform side;
    `SourceType` and `PluginSource` in `source_type.dart`), `plugin.dart`
    (`MapLibrePlugin`; its layer classes extend `PluginStyleLayer` of
    `layers/style_layer.dart`),
    `style_state.dart` (global state, and the mixin of the light, sky,
    terrain, global state and transition), the light `style_light.g.dart`
    and the sky `style_sky.g.dart` (generated, on the base class of
    `style_root_property.dart`, parts of `layers/style_layer.dart` for its
    typed properties), and
    `style_backend.dart`, what the style collections need from a platform.
  - `lib/src/widget/`: `MapLibreMap` and its state, `map_child.dart`,
    `map_child_registry.dart`, and `inherited_model.dart` behind
    `MapController.of`, `CameraPosition.of` and `MapOptions.of`.
  - `lib/src/network.dart`: `MapLibreNetwork`.
  - `lib/src/logging.dart`: `MapLibreLog`, the map log.
- `packages/maplibre_geolocator`: adapter from `geolocator` positions to
  `UserLocationLayer`.
- `packages/maplibre_debug`: the debug overlay plugins of mln-rs
  (collision boxes, tile boundaries), built from the crate in `rust/` by
  `hook/build.dart`.
- `packages/maplibre_native`: every platform, on the C API of
  `maplibre_native_ffi` from pub.dev, and on web on its WebAssembly build.
  - `lib/src/mln.dart`: the binding of the platform, a conditional export
    of `maplibre_native_ffi` or the web binding.
  - `lib/src/map_state.dart`, `style_controller.dart`, `extensions.dart`,
    `logging.dart`: shared by every platform.
  - `lib/src/gestures/map_gesture_detector.dart`: hands the raw pointers to
    the gesture recognizer of mln-rs, which `_NativeGestures` of
    `map_state.dart` ticks.
  - `lib/src/map_renderer.dart` and `lib/src/frame_target.dart`:
    `MapRenderer` and the `FrameTarget` of each platform
    (`lib/src/<platform>/*_target.dart`).
  - `lib/src/web/`: the web renderer, the runtime loader, the plugin class,
    and `mln/`, the `dart:js_interop` binding generated by
    `tool/codegen/mln_web.py`.
  - `lib/src/database.dart` and `lib/src/offline_manager.dart`.
  - `lib/src/registry.dart`: builds the registry of every runtime from
    `MapLibreRegistry`, loads its plugins and answers the tile requests of
    its source types.
  - `desktop/`: C++ shared by the Windows and Linux plugins; its C API
    `desktop/include/maplibre_native/maplibre_native_api.h` is bound in
    `lib/src/desktop/bindings.g.dart`.
  - `windows/`, `linux/`: the C++ plugins.
  - `android/`: the Kotlin plugin; `MaplibreNativeApi.kt` is bound in
    `lib/src/android/bindings.g.dart`.
  - `darwin/`: the Objective-C plugin for iOS and macOS, a SwiftPM package;
    its C API
    `darwin/maplibre_native/Sources/maplibre_native/include/maplibre_native/maplibre_native_api.h`
    is bound in `lib/src/darwin/bindings.g.dart`.
- `examples/`: the example app, which runs the integration tests on every
  platform. `integration_test/all_test.dart` runs them in one launch;
  `integration_test/shared/test_map.dart` has the `TestMap` helpers.
  - `lib/app/`: the shell, the side menu, `ExampleScaffold` with its info
    panel, the theme, the router and `examples.dart`, the catalog of pages;
    `kiosk/` has the kiosk route and its `ScenePlayer`.
  - `lib/example/<category>/`: the pages, one file each.
  - `lib/shared/`: keyless styles and data, shared expressions, the
    panel's option widgets and the `Showcase` scenes.
- `website/`, `mkdocs.yml`: the docs site, built by
  `.github/workflows/docs.yml`, which also deploys it with the web demo
  from main. Links from the site to the demo are relative (`demo/`,
  `../../demo/`), because the site lives under a subpath.
- `.github/scripts/llms_txt.py`: run after `zensical build`; writes
  `llms.txt`, `llms-full.txt`, a Markdown copy of every page and the skills
  of `skills/` into `site/`.
- `.github/scripts/watchdog.sh`: stops a stalled CI test run (see
  `tests.md`).
- `skills/`: agent skills for app developers (`maplibre-migrate`). They
  link to the docs pages instead of copying them.
- `tool/codegen/`: the ffigen, jnigen and style layer generators, a package
  outside the workspace (see `build-ci.md`).

## Commands

Run these from the repo root unless noted:

```bash
dart format $(git ls-files '*.dart')
dart analyze --fatal-warnings --fatal-infos
flutter test                                  # inside a package
cd examples && flutter test integration_test/all_test.dart -d windows  # or linux, macos, an iOS simulator, an Android device
cd examples && flutter drive --driver test_driver/integration_test.dart --target integration_test/all_test.dart -d web-server --browser-name chrome  # needs chromedriver on port 4444
cd tool/codegen && dart run ffigen.dart       # after changing the desktop or Darwin C API header
cd tool/codegen && dart run jnigen.dart       # after changing MaplibreNativeApi.kt; build examples for Android in release first
cd tool/codegen && dart run style_layers.dart # after raising maplibre_native_ffi
pip install zensical pyyaml && zensical build --clean && python3 .github/scripts/llms_txt.py  # docs site
packages/maplibre_native/linux/test/run_gl_texture_test.sh  # Linux zero-copy check, no Flutter build needed
```

Building the C library locally is covered in `CONTRIBUTING.md`.

## Working rules

- Record a decision once, in the file of its area: the decision in bold,
  then why. Change an existing entry instead of adding a second one, and
  link to another file instead of restating it. A missing feature of
  `maplibre_native_ffi` goes to `ffi-gaps.md`.
- Update this file, the guidelines and the decision files in the same commit
  as the change they describe.
- Never edit `*.g.dart` by hand. Change the generator in `tool/codegen/`.
- Use conventional commits (`feat(native): …`, `fix: …`, `ci: …`).
- Bugs, features and other open work are tracked in GitHub issues, not in
  files in the repository.
