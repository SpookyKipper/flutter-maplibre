# Serving the patched library from a git URL

`hooks.user_defines.maplibre_native_ffi.local_build` takes a filesystem path
(`bindings/dart/hook/build.dart:32`), never a URL, so the way to consume the
patched engine from a git URL is to make a fork of `maplibre-native-ffi` that
serves it: the Dart package from git, the native library from a release of that
fork. A git checkout of the package carries neither on its own, so the fork has
to add three things.

## What the fork has to carry

- **`bindings/dart/hook/native_release.json`**, the pin that names the release
  and the archives to download. The release workflow writes it and
  `bindings/dart/.gitignore:3` ignores it, so a checkout has none, and without
  it the hook refuses every build:
  `Only a published maplibre_native_ffi package downloads the native library.
  Name a local build in hooks.user_defines.maplibre_native_ffi.local_build.`
  It has to be committed with `git add -f`.
- **Archives** of the patched build, one per preset, published as release
  assets. The hook downloads `$release_url/$tag/<archive>` and checks it against
  the `sha256` the pin records (`_download`, `build.dart:211`).
- **`bindings/dart/pubspec.yaml` stamped with the released version.** A
  checkout says `version: 0.0.0`; the release workflow rewrites it from the tag
  (`tools/release/dart_release.py:24`). A git dependency reports that stamped
  version, and `maplibre_native` pins `maplibre_native_ffi` exactly
  (`maplibre_native_ffi: 0.202611.0` for `maplibre` 0.4.1), so a fork that
  leaves `0.0.0` cannot be used by the app at all.

`write_pin.py` here does the last two, and prints the release and commit
commands. `fork/` holds the four files the fork's branch carries, ready to
copy: see `fork/COPYING.md`.

## Steps

1. Fork `maplibre/maplibre-native-ffi` on GitHub, and make the branch on the
   tag the app resolves:

   ```bash
   gh repo fork maplibre/maplibre-native-ffi --clone
   cd maplibre-native-ffi
   git switch -c patched-202611.0 v0.202611.0
   ```

2. Apply the engine patch — `patches/maplibre-native/0001-…-map-leaves-loaded.patch`
   of `SpookyKipper/flutter-maplibre` — and keep a copy of it in the fork, so
   the binaries can be traced to it:

   ```bash
   git submodule update --init --checkout third_party/maplibre-native
   git -C third_party/maplibre-native am < /path/to/flutter-maplibre/patches/maplibre-native/0001-*.patch
   mkdir -p patches && cp /path/to/flutter-maplibre/patches/maplibre-native/0001-*.patch patches/
   ```

   The submodule stays dirty: the patch is not on `maplibre/maplibre-native`, so
   the fork can point at nothing that holds it. That is fine — consumers get
   the archives, not this source — but it means a fresh clone of the fork has to
   repeat this step before rebuilding.

3. Build and package each target the app runs on, and write the pin:

   ```bash
   mise install
   python3 write_pin.py --tag patched-202611.0 --version 0.202611.0 \
     android-arm64-egl android-arm64-vulkan ios-arm64-metal
   ```

   It builds and packages a preset only when it has not been built
   (`mise run build`, `mise run archive-native`); `--skip-build` and
   `--skip-archive` reuse what is there, `--dry-run` prints the pin instead of
   writing it, `--root` points at a checkout elsewhere.

4. Publish the archives. The script prints the exact `gh release create` line
   with the archives it packaged; the asset names must match the pin, so do not
   rename them:

   ```bash
   gh release create patched-202611.0 build/packages/native/dist/*.tar.gz
   ```

5. Commit the pin and the stamped version, and push:

   ```bash
   git add -f bindings/dart/hook/native_release.json bindings/dart/pubspec.yaml
   git commit -m "release: pin 0.202611.0 for patched-202611.0"
   git push -u origin patched-202611.0
   ```

6. Name it in the app's root `pubspec.yaml`. `path:` is needed because the Dart
   package is in `bindings/dart`, and `release_url` because the archives are on
   the fork, not on `maplibre/maplibre-native-ffi`:

   ```yaml
   dependencies:
     maplibre_native_ffi:
       git:
         url: https://github.com/OWNER/maplibre-native-ffi
         ref: patched-202611.0
         path: bindings/dart
   hooks:
     user_defines:
       maplibre_native_ffi:
         release_url: https://github.com/OWNER/maplibre-native-ffi/releases/download
   ```

7. Check that the app took it, rather than a published release:

   ```bash
   flutter pub deps --style=compact | grep maplibre_native_ffi
   # maplibre_native_ffi 0.202611.0 from git ...
   ```

   A build for a target the pin has no archive for fails with
   `publishes no archives for <platform> <backend>; expected one`, which is the
   pin doing its job: add that preset in step 3 and a new release.

## Presets

One archive per platform and backend; `platforms` in the pin records each
platform's `defaultBackend`, and the hook takes that one unless the app names
another:

```yaml
hooks:
  user_defines:
    maplibre_native_ffi:
      backend:
        android: vulkan
```

| Platform | Presets |
| --- | --- |
| Android | `android-arm64-egl`, `android-arm64-vulkan`, `android-x64-egl`, `android-x64-vulkan`, `android-arm-{egl,vulkan}`, `android-x86-{egl,vulkan}` |
| iOS | `ios-arm64-metal`, `ios-simulator-arm64-metal`, `ios-maccatalyst-arm64-metal` |
| macOS | `macos-arm64-{metal,vulkan,egl}`, `macos-x64-metal` |
| Linux | `linux-gnu-x64-{vulkan,egl}`, and `linux-gnu-arm64-…`, `linux-musl-x64-…`, … |
| Windows | `windows-x64-{wgl,vulkan}`, `windows-arm64-…`, `mingw-x64-…` |

Each preset installs to `build/<preset>/install`, and packages to
`build/packages/native/dist/maplibre-native-c-<preset>.tar.gz`
(`CMakePresets.json:11`, `CMakeLists.txt:85`).

## What this does not change

The pin is a cache key, not a fork of the version: the archives hold whatever
was in `third_party/maplibre-native` when they were packaged, and nothing
records that in the package beyond the `patches/` copy in the fork. Rebase
onto a newer tag, re-apply the patch, and re-package under a new tag when the
engine moves, and prefer `local_build` while iterating — it needs no release,
no digests, and no push.

## Checks run

`write_pin.py` against a stand-in checkout: two Android presets on one
platform, one Linux preset, and one preset of another engine build. It wrote
the pin, stamped `version: 0.202611.0`, and selected, for each platform, the
archive whose `sha256` matched the file, mirroring the hook's choice of
`defaultBackend`. It refused a preset packaged twice, a preset from another
build than the rest, and an archive whose top-level directory the hook could
not rename. Not run: a real `maplibre-native-ffi` build, a release upload, or a
`flutter pub get` against a fork — the script reads the archives and their
descriptors exactly as `tools/release/native_package_release.py:artifact_index`
does, and the downloads it pins are the ones `bindings/dart/hook/build.dart`
already reads from an official release.
