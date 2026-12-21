# Handoff: land the vector tile patch in the maplibre-native-ffi fork

A note for whoever picks this up next, human or model. It says what to fetch,
where it goes, what to run, and what not to redo. Everything needed is in the
four files below; nothing here depends on the session that wrote them.

## What this is for

An app on `maplibre` 0.4.1 resolves `maplibre_native_ffi` 0.202611.0, whose
native library is the C++ MapLibre Native engine at
`third_party/maplibre-native` `8e144d0eca082e8350335b2172a6dfdc939b9cef`. The
app shows two vector tile defects there — labels pop out on a zoom level change
instead of fading, and a region flashes the background while its tile loads.
Both are fixed by one engine patch. The app cannot take the patch as Dart code
and cannot build the engine itself, so the fix travels as a fork of
`maplibre-native-ffi` that carries the patch, publishes built archives, and pins
them so the app can name the fork by git URL.

## Where to grab the files

From `SpookyKipper/flutter-maplibre`, directory
`patches/maplibre-native/packaging/fork/`, on branch
`vibe/maplibre-native-git-url-90584a` (pull request #4, open; use `main` once it
merges):

```
https://raw.githubusercontent.com/SpookyKipper/flutter-maplibre/vibe/maplibre-native-git-url-90584a/patches/maplibre-native/packaging/fork/0087-vector-tile-transition-fades.patch
https://raw.githubusercontent.com/SpookyKipper/flutter-maplibre/vibe/maplibre-native-git-url-90584a/patches/maplibre-native/packaging/fork/write_pin.py
https://raw.githubusercontent.com/SpookyKipper/flutter-maplibre/vibe/maplibre-native-git-url-90584a/patches/maplibre-native/packaging/fork/release.sh
https://raw.githubusercontent.com/SpookyKipper/flutter-maplibre/vibe/maplibre-native-git-url-90584a/patches/maplibre-native/packaging/fork/README.md
```

| File | sha256 | Destination in the fork |
| --- | --- | --- |
| `0087-vector-tile-transition-fades.patch` | `b46ce76df063c9a54d1b75f8b1b2f5ae5f106c736417e88a87ae31afd6c86b3c` | `patches/maplibre-native/0087-vector-tile-transition-fades.patch` |
| `write_pin.py` | `ebb57f37b0a29d20e2429851d474251d28d9b352119f2bc98c2cc56ff886a91a` | `tools/fork-release/write_pin.py` |
| `release.sh` | `6f4ed8f1a71cf04f47c78523386bb7656bb30954447eda43065a9881514dbc58` | `tools/fork-release/release.sh` (mode 755) |
| `README.md` | `98829b93bb304bcece7fb7509f0a190df0514ab1de14415e80e68074a2d5ae4b` | `tools/fork-release/README.md` |

## Step 1: put them on a branch of the fork

The fork is `SpookyKipper/maplibre-native-ffi`. Writes to it need a session or
credential that has it in scope; a session that only has `flutter-maplibre` gets
`GitHub repository spookykipper/maplibre-native-ffi is not in this session, so
pushes to it are refused`.

The branch **must** start at the tag, not at `main`: `main` carries the later
`mln-rs` engine, and this patch is against the C++ tree that `v0.202611.0`
pins.

```bash
git clone https://github.com/SpookyKipper/maplibre-native-ffi ~/ffi
cd ~/ffi
git switch -c patched-202611.0 v0.202611.0
mkdir -p tools/fork-release
# place the four files per the table, then:
chmod +x tools/fork-release/release.sh
git add patches tools
git commit -m "fix(renderer): fade symbols out, and keep the zoom a map leaves loaded"
git push -u origin patched-202611.0
```

Do not patch the submodule by hand and do not commit a dirty submodule: the fork
applies everything under `patches/maplibre-native/*.patch` itself, through its
`deps.submodules` mise provider (`tools/deps/sync-submodules`), in filename
order. `0087` was rebased onto the 86 patches already there; three files
conflicted and were resolved keeping both sides — the fork's
`releaseRenderData()` alongside the new `updateFadingTiles(TimePoint)`, and a
second `updateFadingTiles()` call site the fork's own patch adds now passes the
frame's time.

## Step 2: build, publish, pin

On a machine with the toolchain (`mise install` fetches it; an Android build
also needs the SDK/NDK that `mise run android-sdk-packages` installs):

```bash
cd ~/ffi
tools/fork-release/release.sh --tag patched-202611.0 --version 0.202611.0 \
  android-arm64-egl android-arm64-vulkan
```

Add or swap presets for the platforms the app runs on: `ios-arm64-metal`,
`ios-simulator-arm64-metal`, `macos-arm64-metal`, `linux-gnu-x64-vulkan`, and so
on. The script:

1. syncs the submodule worktree, which applies `patches/maplibre-native`;
2. builds and packages each preset not built yet (`mise run build <preset>`,
   `mise run archive-native <preset>`), leaving
   `build/packages/native/dist/maplibre-native-c-<preset>.tar.gz`;
3. writes `bindings/dart/hook/native_release.json` — release tag, platform
   defaults, and each archive's sha256 — and stamps
   `bindings/dart/pubspec.yaml` with `version: 0.202611.0`;
4. creates the release `patched-202611.0`, uploads the archives, commits the pin
   with `git add -f` and pushes. `--no-push` commits without pushing.

## Step 3: point the app at it

In the app's root `pubspec.yaml` (`BusApp`, `/media/s/Docu/GitK/BusApp`):

```yaml
dependencies:
  maplibre_native_ffi:
    git:
      url: https://github.com/SpookyKipper/maplibre-native-ffi
      ref: patched-202611.0
      path: bindings/dart
hooks:
  user_defines:
    maplibre_native_ffi:
      release_url: https://github.com/SpookyKipper/maplibre-native-ffi/releases/download
```

`path` and `release_url` are both required: the Dart package sits in
`bindings/dart`, and the default download host is the upstream repository, whose
`patched-202611.0` tag has no assets. Then:

```bash
flutter pub deps --style=compact | grep maplibre_native_ffi   # expect: 0.202611.0 from git
```

## Rules that are easy to get wrong

- **The version is the engine's, not the release tag's.** `maplibre_native`
  depends on `maplibre_native_ffi` at exactly `0.202611.0`, so a git dependency
  must report that version; a checkout reports `0.0.0` and pub refuses it
  outright. That is why `write_pin.py` stamps it rather than
  `tools/release/dart_release.py`, which derives the version from the tag. The
  tag itself is free-form.
- **`bindings/dart/hook/native_release.json` is gitignored**
  (`bindings/dart/.gitignore:3`). Commit it with `git add -f`, or the app's
  build fails with "Only a published maplibre_native_ffi package downloads the
  native library".
- **Never rename or re-upload an asset of an existing release** under the same
  tag: the pin records the sha256 of each archive and the hook verifies it.
  Publish a new tag instead.
- **Do not use the patch at
  `patches/maplibre-native/0001-fix-renderer-fade-symbols-out-and-keep-the-zoom-a-map-leaves-loaded.patch`**
  of the same repository. That one is against `8e144d0` alone and does not apply
  on top of the fork's 86 patches; `0087` is the rebased one.
- **Upstream is untouched.** Nothing here is proposed to
  `maplibre/maplibre-native` or `maplibre/maplibre-native-ffi`; `Upstream: not
  proposed` in the patch says so.

## Already checked, so don't redo it

- `git apply` of `0087` on a worktree carrying the fork's patches: clean, and it
  leaves the same 13 files as the merge it came from.
- `g++ -std=c++20 -fsyntax-only` clean on `render_orchestrator.cpp`,
  `tile_pyramid.cpp`, `render_tile_source.cpp`, `render_tile.cpp`,
  `render_image_source.cpp`, `geometry_tile.cpp`, `placement.cpp`, against the
  pinned tree and its vendored headers.
- `write_pin.py` against a stand-in checkout: pin written, version stamped, each
  platform's `defaultBackend` resolved to the archive whose digest matched, and
  a duplicate preset, a foreign build, an unrenamable archive root, a
  non-checkout tree and an unusable version all refused.

Not checked, and what remains to do: a real CMake build of the fork, the
archives, the release upload, and the app's `flutter pub get` against it. Then
the two behaviors on a device with a continuous map — labels fade out over the
style's `transition` while the next zoom level's labels fade in, and no
background shows where tiles were drawn while the new zoom loads.
