# maplibre-native patch: vector tile transitions

One engine fix for the same two vector tile behaviors that `patches/mln-rs`
fixes, aimed at the other engine: the C++ MapLibre Native tree that
`maplibre_native_ffi` 0.202611.0 vendors as its `third_party/maplibre-native`
submodule, pinned at `8e144d0eca082e8350335b2172a6dfdc939b9cef`. Use this
directory when the app resolves `maplibre_native_ffi` 0.202611.0 (the
`maplibre` 0.4.1 line); use `patches/mln-rs` when it resolves 0.202612.5 or
later, which is the `mln-rs` renderer. Delete this directory once a
`maplibre_native_ffi` release on the C++ engine carries it.

## 0001 fix(renderer): fade symbols out, and keep the zoom a map leaves loaded

**The labels popped out.** Opacity steps by the time since the previous
placement, over the fade duration, and placement ran at most once per fade
duration (`Placement::getUpdatePeriod`, `src/mln/text/placement.cpp:1307`,
which returns `max(DEFAULT_TRANSITION_DURATION, style transition)`). So a
symbol that stopped showing stepped by its whole fade at once, one fade
duration late, and vanished. Only newly added buckets shortened the wait to
30 ms (`src/mln/renderer/render_orchestrator.cpp:547`), which is why labels
faded in properly and popped out. The tile a departed symbol was placed on was
also held for exactly two placements (`GeometryTile::FadeState`), which is
less than one fade, so the fade had nowhere to run.

Placement now also runs 30 ms after the last commit while any tile is held for
its symbols to fade out, or while what shows is still fading toward what
placement places, tilted views included (`PlacementController::fadesInProgress`
next to `hasTransitions`). A departed tile is held until the fade it started
has run, for the fade duration plus a 50 ms margin, and goes with the placement
after that.

**The background flashed.** While a region's own tile loads, it draws the
nearest loaded ancestor of the cover, which `algorithm::updateRenderables`
finds by ascending through `TilePyramid::getTile`
(`src/mln/renderer/tile_pyramid.hpp:48`) — the pyramid, not the cache. A tile
the view left was retained only `if (tile.holdForFade())`
(`src/mln/renderer/tile_pyramid.cpp:236`), so a departed tile that wasn't
fading went to the cache, or was dropped where the cache is off (`cache.setSize(0)`
for a map with the tile cache disabled), and the ascent found nothing: the
region showed the background from the frame the old tile left until the new one
loaded.

A departed geometry tile now stays loaded for two seconds after it stops being
ideal, retained as `TileNecessity::Optional` so it requests nothing, so the
ascent still finds the zoom the map showed a frame before. It is not added to
the render set, so it draws only as the stand-in it already was.

## Applying it

```bash
gh repo clone maplibre/maplibre-native-ffi ~/maplibre-native-ffi
cd ~/maplibre-native-ffi
git checkout v0.202611.0
git submodule update --init --checkout third_party/maplibre-native
git -C third_party/maplibre-native am < 0001-fix-renderer-fade-symbols-out-and-keep-the-zoom-a-map-leaves-loaded.patch
```

`--checkout` is what pulls the vendored tree: both submodules are declared
`update = none`, so a plain `git submodule update` skips them.

Then build the C library out of that checkout, one preset per platform you run
the app on:

```bash
mise install                    # the pinned toolchain, once
mise run build                  # the host preset: linux-gnu-x64-vulkan on Linux x64
mise run build android-arm64-egl  # the phone
```

Each preset installs under `build/<preset>/install`, beside its build tree.
Point the app's root `pubspec.yaml` at the build root once, and the hook picks
the install that serves the platform it is building for:

```yaml
hooks:
  user_defines:
    maplibre_native_ffi:
      local_build: /home/you/maplibre-native-ffi/build
```

Any backend of a platform serves by default; set
`hooks.user_defines.maplibre_native_ffi.backend.android: vulkan` only to make a
platform take a particular one out of several installs.

`local_build` is a filesystem path, never a git URL: `bindings/dart/hook/`
`build.dart:129` reads it as an install prefix, or as a directory holding
installs one level down, and takes the library out of the `lib/` of the one
whose `share/maplibre-native-c/artifact.json` names the platform being built
(`build.dart:206`). Naming `build/android-arm64-egl/install` instead pins one
platform, which then fails the app's other targets. `/build/` is ignored by
the `maplibre-native-ffi` checkout, so a `git status` there stays clean.

## Checks run

`g++ -std=c++20 -fsyntax-only` over each translation unit the patch touches —
`render_orchestrator.cpp`, `tile_pyramid.cpp`, `geometry_tile.cpp`,
`render_tile.cpp`, `placement.cpp`, `render_tile_source.cpp`,
`render_image_source.cpp`, `style/layer.cpp` — against this revision and its
vendored headers, with every file clean. The commit was then verified to apply
with `git am` onto a pristine `8e144d0` worktree and to reproduce the same
tree.

Not run here: no CMake/MapLibre build, no renderer, no device. Nothing below
the syntax check has been exercised, so the two behaviors are unverified
pixels — check them on a device with a continuous map:

- zoom in and out past a label layer's zoom range: the labels fade out over
  the style's `transition` while the next zoom level's labels fade in, rather
  than disappearing.
- zoom with the tile cache off (`TileCacheMode`/`map.setTileCache...`) or after
  panning a tile out of the cache: no background shows where tiles were drawn
  while the new zoom loads.
- a plain pan and a rotate: no stale tile lingers, and a tile the view leaves
  is not drawn on top of the new one.

## What the app still cannot do

The label fade duration follows the style's `transition` (300 ms by default),
and an app cannot set the map's own `fadeDuration`: the C API has no option for
it, same gap as noted for `mln-rs` in `.agents/decisions/ffi-gaps.md`.
