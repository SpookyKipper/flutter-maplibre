# The fork branch, ready to copy

The four files beside this one are the content of a `patched-202611.0` branch of
a `maplibre-native-ffi` fork made at `v0.202611.0`. They are copies of what that
branch carries, kept here because the fork is outside this session's
repositories, so a push to it is refused while this repository's is not. Copy
them into your fork, commit, push:

| Copy | To the fork as |
| --- | --- |
| `0087-vector-tile-transition-fades.patch` | `patches/maplibre-native/0087-vector-tile-transition-fades.patch` |
| `write_pin.py` | `tools/fork-release/write_pin.py` |
| `release.sh` | `tools/fork-release/release.sh` |
| `README.md` | `tools/fork-release/README.md` |

```bash
cd ~/maplibre-native-ffi
git switch -c patched-202611.0 v0.202611.0
mkdir -p tools/fork-release
cp /path/to/this/directory/0087-vector-tile-transition-fades.patch patches/maplibre-native/
cp /path/to/this/directory/{write_pin.py,release.sh,README.md} tools/fork-release/
chmod +x tools/fork-release/release.sh
git add patches tools
git commit -m "fix(renderer): fade symbols out, and keep the zoom a map leaves loaded"
git push -u origin patched-202611.0
```

`tools/fork-release/release.sh` then builds, publishes and pins the archives on
a machine with the toolchain, as its README says. `HANDOFF.md` is the same
work as a note to hand to someone else, with the URLs, digests and rules.

## Why this patch and not the one in `patches/maplibre-native/`

The patch in `patches/maplibre-native/` of this repository is against
`8e144d0` alone. A fork at `v0.202611.0` already applies 86 patches under its
own `patches/maplibre-native/`, three of which touch the same files, so that
patch does not apply there; this one is rebased onto them.

Its conflicts were resolved by keeping both sides: the fork's
`releaseRenderData()` and the new `updateFadingTiles(TimePoint)`, and the second
`updateFadingTiles()` call site that the fork's own patch adds now passes the
frame's time.

Checked: `git apply` of it on a worktree carrying the fork's patches is clean
and leaves the same 13 files as the merge it came from, and
`g++ -std=c++20 -fsyntax-only` is clean on every translation unit it touches —
`render_orchestrator.cpp`, `tile_pyramid.cpp`, `render_tile_source.cpp`,
`render_tile.cpp`, `render_image_source.cpp`, `geometry_tile.cpp`,
`placement.cpp`. Not checked: a build of the fork, its archives, or a release.
