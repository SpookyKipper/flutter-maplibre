# mln-rs patches: vector tile transitions

Two engine fixes for vector tiles that `maplibre_native` needs but cannot
carry, because the renderer is `mln-rs` and arrives as a prebuilt C library
through `maplibre_native_ffi` (see `.agents/decisions/architecture.md`). They
are patches to `mln-rs` at `7c072e8ce2137bcd3f74143bd044ee8569207009`, the
revision the pinned `maplibre_native_ffi` 0.202612.5 builds from, ready to
open against [maplibre/mln-rs](https://github.com/maplibre/mln-rs). Delete
this directory once a `maplibre_native_ffi` release carries them.

## 0001 fix(placement): fade symbols out over the fade duration

A continuous map steps its symbols' opacity on placement commits by the time
since the previous one, and placements ran at most once per fade duration.
A symbol that stopped showing therefore stepped by the whole fade at once: it
disappeared, one fade duration late, where it should have faded. New symbols
faded in properly only because new buckets shorten the wait to 30 ms
(`Prepared::SOON`), which is why the fade-in looked right and the fade-out
did not.

Placements now also run that soon while anything that shows is still fading,
so the opacity follows the fade frame by frame, tilted views included. The
tile a fading symbol was placed on stays rendered for the fade duration and
the placement that ends it, instead of for two placements.

`FrameInfo.placement_fade` becomes the progress of the fade in flight rather
than the time since the last commit, which per-frame placements would reset
every frame.

## 0002 fix(tile_store): keep departed vector tiles while their replacement loads

The stand-in a region draws while its own tile loads is the nearest loaded
ancestor of the cover, which the store pops back from the cache when it left.
Nothing stands in once the cache let go of that ancestor, or once a map that
turned the tile cache off released it, so the region shows the background
from the frame the old tile leaves until the new one loads.

A vector tile now stays loaded, in the cover and requesting nothing, while a
tile that replaces it may still be loading, so the zoom the map left keeps
drawing through the stand-in path that already exists. Raster tiles keep
fading out to their replacement instead.

## Applying them

```bash
gh repo clone maplibre/mln-rs ~/mln-rs
cd ~/mln-rs
git checkout 7c072e8ce2137bcd3f74143bd044ee8569207009
git am < 0001-fix-placement-fade-symbols-out-over-the-fade-duratio.patch
git am < 0002-fix-tile_store-keep-departed-vector-tiles-while-thei.patch
cargo test -p mln-rs-engine --lib
```

To see them in the app before they reach a release, build the C library from
a `maplibre-native-ffi` checkout at `v0.202612.5` whose `mln-rs` submodule has
these commits, and point the root `pubspec.yaml` at that build root as
`CONTRIBUTING.md` describes under *Building the C library locally*
(`hooks.user_defines.maplibre_native_ffi.local_build`).

## Checks run

`cargo check -p mln-rs --all-targets` and `cargo test -p mln-rs-engine --lib`
at the tip of the series: 2040 passed, with `retention` covering both
observable behaviors (`a_tile_the_view_leaves_stands_in_while_its_replacement_loads`,
`a_tile_the_view_leaves_stands_in_without_a_cache`,
`a_tile_the_view_leaves_is_held_for_its_symbols_fade`). The only lib test that
fails in the sandbox these were written in is
`storage::ureq_transport::tests::falls_back_from_an_address_that_drops_connects`,
which passes with the sandbox's proxy variables unset and is untouched by
either patch. The integration tests in `mln-rs/tests` need a GPU backend and
did not run there.

## What `maplibre_native` still cannot do

The label fade duration follows the style's `transition` (300 ms by
default), and an app cannot set the map's own `fade_duration`: the C API has
no option for it. See the entry in `.agents/decisions/ffi-gaps.md`.
