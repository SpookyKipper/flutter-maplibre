---
title: 'Upgrade to 0.5'
icon: lucide/arrow-up-right
description: 'Every breaking change of 0.5 and how to update code written for 0.4.'
---

# Upgrade from 0.4.x to 0.5

In 0.5, Android, iOS, macOS, Windows and Linux render with
[mln-rs](https://github.com/maplibre/mln-rs), through version 0.202612.5 of
[maplibre-native-ffi](https://github.com/maplibre/maplibre-native-ffi), and
web renders with its WebAssembly build. The
[changelog](https://pub.dev/packages/maplibre/changelog) lists every change.

## 1. Update the dependency

```yaml title="pubspec.yaml"
dependencies:
  maplibre: ^0.5.0
```

Remove `hooks.user_defines.maplibre_native_ffi.backend` from your
`pubspec.yaml` if you set it. The C library now picks its backend at run
time: Vulkan on Windows and Linux, OpenGL ES on Android, and Metal on iOS and
macOS.

## 2. Removed API

| 0.4                                  | 0.5                                                   |
|--------------------------------------|-------------------------------------------------------|
| `MapOptions.debugOverlays`, `MapDebugOverlays` | Removed. The `maplibre_debug` package draws collision boxes and tile boundaries as style layers. |
| `VideoSource`                        | Removed.                                              |
| `onContextLost`, `onContextRestored`, `onProjectionChanged` | Removed.                       |
| `window.flutterMapLibre` gl-js and PMTiles options | Replaced by `nativeFfiBaseUrl` and `nativeFfiRuntimeBaseUrl`, see [Platform setup](../getting-started/platforms.md#web). |
| `OfflineTileCountLimitException`     | Removed. Regions have no tile count limit.            |
| `MapLibreNativeView` (`maplibre_native`) | Removed. Use `MapLibreMap`.                      |
| `MapOptions(fastPforEnabled: …)`     | Removed. MLT tiles that use FastPFOR always decode.   |
| `MapController.dumpDebugLogs()`      | Removed. Collect the messages of `MapLibreLog.onMessage` instead. |
| `MapLogCategory.shader`, `.jni`, `.android` | Removed. Such messages arrive as `general`. |
| `MapLibreNetwork.requestHeaders`, `RequestHeaders`, `urlTransform`, `UrlTransform` | Replaced by `MapLibreNetwork.requestTransform` and `RequestChange`, see below. |
| `MapEventTile.wrap`                  | Removed.                                              |
| `MapPlugin`                          | Renamed to `MapChild`, with the same parameters.      |
| `MapGestures(scrollWheel: false)` and the other `bool` switches | `MapGestures(scrollWheel: null)`: each gesture takes an options class (`DragGesture`, `PinchGesture`, …), and `null` turns it off. `MapGestures.none(drag: DragGesture())` turns one on. |
| `MapGestures(rotateThreshold: 15)`, `copyWith` | `MapGestures(pinch: PinchGesture(rotateThreshold: 13))`; `copyWith` is gone. |
| `MapGestures(fling: false)`          | `MapOptions(momentum: CameraMomentum.none())`, see [Gestures](../map.md#gestures). `MapOptions.momentum` sets the glide of each axis. |
| `GestureCameraSink`, `GestureCameraUpdate`, `GestureVelocity`, `MapGestureDetector` and the momentum constants (`maplibre_platform_interface`) | Removed. A platform builds its gesture detector in `MapLibreMapState.gestureDetector` from `MapGestureHandlers`. |

## 3. Request transform

`MapLibreNetwork.requestTransform` changes both the URL and the headers of a
request, in one callback that may be asynchronous. Move the header rules
into it and match the URL yourself:

```dart
// 0.4
MapLibreNetwork.requestHeaders = [
  RequestHeaders({'Authorization': 'Bearer $token'}, url: 'https://tiles.example.com/**'),
];
MapLibreNetwork.urlTransform = (url, kind) => '$url?key=$apiKey';

// 0.5
MapLibreNetwork.requestTransform = (url, kind) => RequestChange(
  url: '$url?key=$apiKey',
  headers: url.startsWith('https://tiles.example.com/')
      ? {'Authorization': 'Bearer $token'}
      : const {},
);
```

Return null to send a request as it is. See [Network](../network.md).

## 4. Camera limits

`MapOptions.maxPitch` is a `PitchLimit` instead of a `double`, and the
default limits follow the camera's distance: the pitch ceiling rises from 0°
at zoom 3 to 60° at zoom 16, and the map stays north up below zoom 5.5
(`MapOptions.bearingLimit`). The camera of a style is limited too. To keep
the limits of 0.4:

```dart
// 0.4
MapOptions(maxPitch: 85)

// 0.5
MapOptions(maxPitch: .fixed(85), bearingLimit: .free())
```

See [Camera limits](../map.md#camera-limits).

## 5. Padding and focus

The camera has no padding. `MapOptions.padding` sets the area of the map
that the user can see, for example clear of a bottom sheet, and applies to
every camera move and fit. `CameraPosition.focus` sets where the center
draws in that area, as an `Alignment`, for example low on the screen for
navigation:

```dart
// 0.4
controller.moveCamera(
  CameraUpdate.position(padding: EdgeInsets.only(bottom: sheetHeight)),
);
controller.moveCamera(CameraUpdate.bounds(bounds, padding: EdgeInsets.all(50)));

// 0.5
MapOptions(padding: EdgeInsets.only(bottom: sheetHeight))
controller.moveCamera(const CameraUpdate.position(focus: Alignment(0, 0.5)));
controller.moveCamera(CameraUpdate.bounds(bounds, margin: EdgeInsets.all(50)));
```

The `margin` of a fit keeps space around the target but doesn't move the
focus. To fit a target into a frame off the middle, set the `focus` of the
fit to the middle of that frame.

## 6. Behavior changes

- Web renders with mln-rs, as every other platform does, instead of
  maplibre-gl-js. Maps behave the same on every platform. The first map
  downloads about 2.8 MB, which `MapLibreMap.preload()` can start earlier.
  `maplibre_native` implements web too, so remove `maplibre_web` if your
  app depends on it directly.

- `StyleController.setProjection` (globe, vertical perspective) and
  `StyleController.light` now work on every platform, not only on web.
- `MapOptions.localIdeographFontFamily` is now the `bool`
  `MapOptions.localIdeographs`, on by default, which draws CJK labels with
  the device's fonts on every platform. The system picks the fonts, so
  replace a font-family list with `true`, and `null` with `false`.
- Labels take the letter forms of the app's locale where a font has them,
  such as Serbian Cyrillic or Traditional Chinese. Set
  `MapOptions.textLanguage` for another language.
- `MapCompass` follows the roll of the camera and the projection, not only
  the bearing.
- After a fling, the map glides with the momentum of mln-rs on every
  platform, including web. A bearing that ends within 7° of north snaps to
  north. A scroll wheel or a double tap zooms in eased steps, and quick wheel
  notches merge into one zoom, on every platform.
- The gesture recognizer of mln-rs recognizes the gestures from the raw
  pointers on every platform. A right-button or Ctrl + left-button drag
  turns the map 0.5° per pixel to the right, the same above and below the
  center, and tilts it 0.5° per pixel. `PinchGesture.rotateThreshold` is in
  logical pixels along the circle of the fingers, 25 by default, instead
  of degrees; a value of 15 degrees is about 13 px for fingers 100 px
  apart. A double tap and drag zooms even when `onDoubleClick` prevents the
  double tap zoom. A two-finger tap zooms out (`MapGestures.twoFingerTap`).
  A map in a scroll view takes every drag that starts on it while it can
  pan, and a scroll wheel over it doesn't scroll the view.
- A source in `style.sources` that loads a TileJSON (`url`) takes the
  TileJSON's attribution, but its `minZoom`, `maxZoom` and `bounds` are
  the ones of the style JSON, not of the TileJSON.
- A turn gesture slows down near north, and a drag or fling past
  `maxBounds` stretches a little beyond them and springs back on release.
- `MapLibreNetwork.offline` works on web too. While it is false, maps
  follow the device's connectivity and retry when it comes back.
- `StyleLayers.move`, `StyleLayer.moveBelow` and `StyleController.batch`
  return a `Future` that completes once the map made the changes. Await
  them, or wrap them in `unawaited()` where the `unawaited_futures` lint
  asks for it. A style change that returns no future and that the map
  rejects, such as a layer property, now goes to `MapLibreLog`.
- `MapOptions.minPitch` and `maxPitch` accept up to 180° on every platform,
  not only up to 60° off web and 85° on web.
