## Unreleased

### Breaking Changes

- Android, iOS, macOS, Windows and Linux render with mln-rs through
  maplibre-native-ffi 0.202612.5. The `maplibre_native_ffi` backend user
  define is gone. See the
  [migration guide](https://maplibre.org/flutter-maplibre/docs/migrate/upgrade-from-v0.4.x/).
- `MapDebugOverlays.renderingStats` and `OfflineTileCountLimitException` were
  removed.
- Web renders with mln-rs, the engine of the other platforms, instead of
  maplibre-gl-js. The `window.flutterMapLibre` options changed, and the
  first map downloads about 2.8 MB. The web-only `VideoSource`,
  `MapOptions.debugOverlays`, `onContextLost`, `onContextRestored` and
  `onProjectionChanged` were removed. `maplibre_native` now implements web
  too, and `maplibre_web` is discontinued.
- The unused `MapLibreNativeView` widget of `maplibre_native` was removed;
  use `MapLibreMap`.
- `MapOptions.fastPforEnabled` was removed: MLT tiles that use FastPFOR
  always decode.
- `MapOptions.localIdeographFontFamily` is now the `bool`
  `MapOptions.localIdeographs`, on by default.
- `MapGestures.fling` is replaced by `MapOptions.momentum`, the glide of
  each camera axis after a release (`CameraMomentum`, `AxisMomentum`).
- `MapGestures` takes one options class per gesture (`PinchGesture`,
  `TapZoomGesture`, …) instead of a `bool`, and `null` turns a gesture off.
  The options set the zoom levels, speeds and anchors of each gesture.
  `MapGestures` is sealed: `MapGestures()` and `MapGestures.none()` create
  `DirectGestures`.
- `PinchGesture.rotateThreshold` (was `MapGestures.rotateThreshold`) is in
  logical pixels (25 by default), and a secondary drag turns the map the
  same way above and below the center.
- `GestureCameraSink` and `MapGestureDetector` are removed from the platform
  interface; a platform builds its detector in
  `MapLibreMapState.gestureDetector`.
- `StyleLayers.move`, `StyleLayer.moveBelow` and `StyleController.batch`
  return a `Future` that completes once the map made the changes.
- `MapLibreNetwork.requestTransform` with `RequestChange` replaces
  `requestHeaders` and `urlTransform`: one callback, which may be
  asynchronous, changes the URL and headers of each request.
- `MapController.dumpDebugLogs()` and the `shader`, `jni` and `android`
  values of `MapLogCategory` were removed.
- A source that loads a TileJSON takes only its attribution into
  `style.sources`, not its zoom range or bounds.
- `MapOptions.maxPitch` is a `PitchLimit`, fixed or rising with the zoom. By
  default the pitch ceiling rises from 0° at zoom 3 to 60° at zoom 16, and
  the map stays north up below zoom 5.5 (`MapOptions.bearingLimit`).
- `MapOptions.padding` sets the visible area of the map, and
  `CameraPosition.focus` where the camera's center draws in it. They replace
  the `padding` of `CameraPosition` and `CameraUpdate.position`. Camera fits
  take a `margin` instead of `padding`, and an optional `focus`.
- `MapEventTile.wrap` was removed.
- `MapPlugin` is renamed to `MapChild`, so that "plugin" means an engine
  plugin of `MapLibreRegistry`.

### Features

- `LayerAnchor.belowLabels()`, `belowWhere` and `aboveWhere` place a layer
  next to the style layer that a test picks, such as below the labels of
  whichever style is shown
  ([#767](https://github.com/maplibre/flutter-maplibre/issues/767)).
- `MapLibreRegistry.addSourceType` adds source types whose tiles Dart
  serves per tile as GeoJSON, MVT, MLT or images, shown through a
  `PluginSource`, and `style.sources.invalidateTiles` makes such a source
  load its tiles again
  ([#655](https://github.com/maplibre/flutter-maplibre/issues/655)).
- `MapLibreRegistry.addPlugin` loads engine plugins written in Rust, which
  add layer types, expressions and projections without a Dart call per
  frame or tile. The new `maplibre_debug` package draws collision
  boxes and tile boundaries with one
  ([#733](https://github.com/maplibre/flutter-maplibre/issues/733)).
- `MapOptions.fallbackFonts` (`FontFace`, also from app assets) draws
  complex scripts such as Devanagari or Myanmar with font files, and
  `MapOptions.systemFonts` turns the device's fonts off
  ([#763](https://github.com/maplibre/flutter-maplibre/issues/763)).
- `OfflineManager.getRegionExpiry` (`OfflineRegionExpiry`) tells when the
  resources of an offline region go stale and stop being usable offline
  ([#762](https://github.com/maplibre/flutter-maplibre/issues/762)).
- `CameraAnimation.fly` takes a `maxDuration`, past which it jumps;
  `MapOptions.boundsAnimation` eases the camera into limits that get
  tighter; `MapOptions.styleTransitionCurve` sets the curve of style
  transitions; and the camera events report the `movements`
  (`CameraMovement`) of a gesture
  ([#770](https://github.com/maplibre/flutter-maplibre/issues/770)).
- Maps render about as many frames as the display shows, and
  `MapOptions.maxFrameRate` caps the frames per second lower
  ([#764](https://github.com/maplibre/flutter-maplibre/issues/764)).
- `MapOptions.loadColor` shows a color until the map's first frame, and
  `MapOptions.terrainSkirts` and `terrainDrapeMemoryLimit` tune the 3D
  terrain ([#764](https://github.com/maplibre/flutter-maplibre/issues/764)).
- `MapGestures.cooperative()` (`CooperativeGestures`) leaves one-finger
  drags and plain scroll wheel turns to the page around the map, with a hint
  over the map ([#653](https://github.com/maplibre/flutter-maplibre/issues/653)).
- `MapGestures.metrics` (`GestureMetrics`), `PinchGesture.zoomThreshold`
  and `TwoFingerDragGesture.slop` tune the slops, the double tap and long
  press timing and the pinch thresholds
  ([#653](https://github.com/maplibre/flutter-maplibre/issues/653)).
- A mouse over a map shows the grab cursor, and grabbing while it drags
  ([#601](https://github.com/maplibre/flutter-maplibre/issues/601)).
- `MapControlButtons` can show globe, terrain and fullscreen toggles
  ([#664](https://github.com/maplibre/flutter-maplibre/issues/664)).
- `MarkerLayer.cluster` and `CircleLayer.cluster` (`LayerCluster`) group
  close points into clusters drawn as circles with their count, and
  `WidgetLayer.cluster` (`WidgetLayerCluster`, `MarkerCluster`) groups close
  widget markers; a tap on a cluster zooms in
  ([#612](https://github.com/maplibre/flutter-maplibre/issues/612)).
- `Expression.evaluate` computes an expression for a zoom level, a feature
  and its state without a map, such as for a legend
  ([#666](https://github.com/maplibre/flutter-maplibre/issues/666)).
- `style.sources.updateImageUrl`, `updateImageBytes` and
  `updateImageProvider` replace the image of an image source
  ([#662](https://github.com/maplibre/flutter-maplibre/issues/662)).
- `GeoJsonSource` takes `filter`, `generateId`, `promoteId` and
  `synchronousTiling`.
- `MapOptions.northOrientation` turns where north points, such as to the
  right on a display mounted on its side
  ([#652](https://github.com/maplibre/flutter-maplibre/issues/652)).
- `MapOptions.tiles` (`TileLoading`) sets which tiles the map prefetches,
  how detailed tiles on pitched views are and whether tiles that left the
  view stay in memory, and maps free their caches when the system runs low
  on memory ([#659](https://github.com/maplibre/flutter-maplibre/issues/659)).
- `MapOptions.elasticity`, `detents` and `notches` tune how gestures
  stretch past limits, stick to values such as north, and report
  `onCameraNotch` for haptic feedback.
- The globe and vertical perspective projections and the style's light on
  every platform.
- `MapLibreMap.preload()` loads the map library on web before the first map.
- 3D terrain with `StyleController.setTerrain` and `terrain`, and its height
  at a coordinate with `MapController.getTerrainElevation`.
- The style's sky, fog and globe atmosphere with `StyleController.sky`.
- Local CJK glyphs (`MapOptions.localIdeographs`) on every platform.
- The camera's field of view and center altitude, `CameraUpdate.lookAt` to
  look at a point from a position in the air, `MapOptions.centerClampedToGround`,
  `MapController.visibleBoundsFor` and `MapController.isCameraMoving`.
- Flings glide with the same momentum on every platform and snap the bearing
  to north when they end close to it.
- Scroll wheel and double tap zoom ease the same way on every platform, and
  quick wheel notches merge into one smooth zoom.
- `UserLocationLayer.trackingAlignment` keeps a tracked location away from
  the center of the map, for example low on the screen for navigation.
- `MapOptions.minPitch` and `maxPitch` accept up to 180° on every platform.
- `MapOptions.textLanguage` draws labels in the letter forms of a language,
  the app's locale by default.
- `MapCompass` points to north with the camera's roll and the projection
  (`MapController.getNorthDirection`).
- `WidgetLayer` markers follow the camera roll and the globe, and hide on its
  far side.
- `WidgetLayer` builds only the markers that show on the map. A marker
  that leaves the map loses its state.
- Shift + drag zooms into a box, and the keyboard pans, zooms, rotates and
  tilts a map that a click focused (`MapGestures.boxZoom`, `keyboard`).
- `QueryGeometry.line` queries the features along a line.
- A two-finger tap zooms out (`MapGestures.twoFingerTap`), and a map in a
  scroll view keeps its drags and scroll wheel zooms.
- A request transform can set `User-Agent` (not on web) and refresh a token
  asynchronously.
- `MapLibreNetwork.offline` works on web, and maps go back online when the
  device does.
- A turn gesture slows down near north, and a drag or fling past `maxBounds`
  rubber-bands and springs back.
- `style.layers.get<T>()` and `style.sources.get<T>()` return a layer or
  source of a type.
- `MapOptions.paddingKeep`, `globePanMode` (turntable or trackball) and
  `cameraProjection` (perspective or oblique), and fits around a fixed
  `center`.
- The style light's `shadowIntensity` casts shadows of 3D layers, and
  `Expression.distanceFromCamera()` filters symbols by their distance.
- Style changes that the map rejects, such as a layer property or feature
  state, are logged to `MapLibreLog` instead of being dropped.
- The style API follows the style spec of mln-rs: `Expression.pitch`,
  `bearing`, `interpolateOklch` and `interpolateOklab`,
  `FillStyleLayer.roundedCornerDistance`, `RasterStyleLayer.layerBlend`,
  more blend modes, `VectorSource.sparse` and the roof properties of
  `FillExtrusionStyleLayer`.
- `MapSnapshotter.takeSnapshot()` renders a style to a PNG image without a
  map on screen, for thumbnails or PDFs.
- `MapController.isOccluded()` tells whether the globe hides a coordinate,
  `getVisibleRegion()` returns the corners of a rotated or tilted view,
  `toWorldPoints()` and `toLngLatsFromWorldPoints()` convert in the map's
  projection, and `isFullyLoaded` reads the load state.

### Bug Fixes

- `MapController.getVisibleBounds` of a map pitched past the horizon ends at
  the horizon instead of including coordinates behind the camera, and holds
  all of a globe that the map shows.
- `maplibre_geolocator` shows no heading for a resting device, where it
  pointed north
  ([#603](https://github.com/maplibre/flutter-maplibre/issues/603)).
- `MapController.getVisibleBounds` of a view across the antimeridian spans
  it instead of almost the whole world.
- A map whose renderer fails, for example after a GPU reset, attaches its
  render target again instead of freezing.
- A map fills its whole area after the screen's pixel ratio changes, such as
  the first map of an Android app
  ([#726](https://github.com/maplibre/flutter-maplibre/issues/726)).
- A map that comes back from the background shows its tiles and labels at
  once, without its background flashing or labels fading in, and answers
  feature queries while the app is hidden
  ([#727](https://github.com/maplibre/flutter-maplibre/issues/727)).
- On web, a right click on the map no longer opens the browser's context
  menu, and a disposed map frees its WebGL context at once.

## 0.4.1

### Features

- Style images: `StyleController.hasImage`, `getImage` and `updateImage` read
  and replace images, and `MapLibreMap.resolveStyleImage` adds missing images
  on demand.
- Feature state with `style.sources.setFeatureState` and a `FeatureRef`, for
  hover and selection styling without data updates.
- `MapOptions.globalState` sets the style's global state, and
  `StyleController.light` and `StyleController.transition` change the light
  and the default transition.
- `MapController.takeSnapshot()` captures the map as a PNG image.
- `MapLibreNetwork.offline` keeps maps and the `OfflineManager` off the
  network. Not on web.
- Debugging: `MapOptions.debugOverlays`, `MapLibreLog.onMessage` for the map
  log (not on web) and `MapController.dumpDebugLogs`.
- A map releases its GPU memory while the app is in the background, so iOS
  is less likely to end the app.

### Bug Fixes

- `MapOptions.maxBounds` keeps the whole view inside the bounds on every
  platform, and a drag near the bounds no longer makes the map jump on web.
- A disposed map no longer stays in memory on Android, and frees its frames
  in Flutter's texture cache on iOS and macOS.
- Removing a map while its style loads no longer throws a debug assertion.

Full Changelog: [v0.4.0...v0.4.1](https://github.com/maplibre/flutter-maplibre/compare/v0.4.0...v0.4.1)

## 0.4.0

The repository moved to
[maplibre/flutter-maplibre](https://github.com/maplibre/flutter-maplibre) and
the website to <https://maplibre.org/flutter-maplibre>.

0.4 replaces the MapLibre Android and iOS SDKs and the WebView desktop
integration with one native implementation for Android, iOS, macOS, Windows
and Linux, built on the
[MapLibre Native C API](https://github.com/maplibre/maplibre-native-ffi), and
uses maplibre-gl-js v6 on web. Every map renders into a Flutter `Texture` and
uses the same gestures on every platform. The
[migration guide](https://maplibre.org/flutter-maplibre/docs/migrate/upgrade-from-v0.3.x/)
covers every API change.

### Breaking Changes

- Packages: `maplibre_android`, `maplibre_ios` and `maplibre_webview` are
  removed. `maplibre` uses `maplibre_web` on web and `maplibre_native` on
  every other platform.
- Platforms: requires Android 7.0 (API level 24) with OpenGL ES 3.0, iOS 15
  and macOS 14.3; iOS and macOS support only Swift Package Manager.
- Web: requires maplibre-gl-js v6, which loads on its own, so remove its
  `<script>` and `<link>` tags from `web/index.html`. Gestures are recognized
  in Flutter; keyboard navigation and box zoom are gone.
- Styles: style layers take typed properties and expressions, `style.layers`
  and `style.sources` replace the layer and source methods, sources have
  named constructors, and `MapOptions.style` takes a `MapStyle`.
- Map API: one callback per map event replaces `onEvent`; camera methods take
  a `CameraUpdate`; `queryRenderedFeatures` replaces the feature queries;
  `MapOptions.movements` and `MapOptions.gestures` replace the gesture flags;
  geobase types such as `GeoBox` replace `LngLatBounds`.
- Annotations and widgets: `UserLocationLayer` replaces the location methods
  and `PermissionManager`, `MarkerLayer.icon` replaces `iconImage`, and UI
  widgets such as `MapCompass` no longer follow the app's Material `Theme`.
- Removed the deprecated APIs and the options of the removed packages. Not on
  web: no globe projection and no `VideoSource`.

### Features

- Windows, macOS and Linux work out of the box, and maps compose with Flutter
  widgets without platform views.
- Typed style expressions and style layers that can be read, changed, moved
  and removed at runtime, with click and hover events.
- Annotation layers keep their place across style changes, can be dragged,
  and report clicks and hovers.
- `UserLocationLayer` shows and follows the user location on every platform;
  the new `maplibre_geolocator` package connects it to `geolocator`.
- `MapPlugin` and `MapAlign` let widgets in `children` add layers, callbacks
  and movement limits to the map.
- Camera: `cameraFor` fits the camera to bounds or points, `stopCamera`
  stops an animation, the camera can roll and take padding, pinches and pans
  keep their momentum after release, a pinch rotates only after a twist
  threshold, and `MapLibreMap.withCamera` sets the camera from `build`.
- Sources: clustered GeoJSON, `querySourceFeatures`, image sources from any
  `ImageProvider`, MapLibre Tiles (MLT) and SDF style images.
- Offline regions of a geometry, such as a route, and `MapLibreNetwork` for
  request headers and URL rewrites.
- `MapLibreMap.paused` stops rendering, and hidden maps pause on their own.
- CJK text with the device's fonts on iOS, macOS and web, and label fade
  transitions that can be turned off.

### Bug Fixes

- A `StyleController` of a replaced style no longer changes the new style.
- `SourceAttribution` updates when sources change.
- Changing a layer in `MapLibreMap.layers` no longer moves it to the top.
- `MarkerLayer` applies `textOpacity` and `iconTranslate`, and
  `PolylineLayer` applies `blur`.
- Web: widgets over the map no longer pass taps through to the map, style
  images keep their size with `--wasm`, zoom on the globe zooms toward the
  pointer, and `animateCamera` no longer hangs when it ends at once.

Full Changelog: [v0.3.7+1...v0.4.0](https://github.com/maplibre/flutter-maplibre/compare/v0.3.7+1...v0.4.0)

## 0.3.7+1

This bug fix release is the last planned release for the v0.3 series. The focus now will be on replacing the MapLibre Android and iOS SDK as well as the WebView desktop integration with [unified C bindings](https://github.com/maplibre/maplibre-native-ffi). Stay tuned!

### Bug Fixes

- Android: dispatch style-loaded callbacks asynchronously so the Android UI
  thread does not wait for the Dart listener to return.
- iOS: remove verbose per-expression style parsing logs from `parseExpression`.

Full Changelog: [v0.3.7...v0.3.7+1](https://github.com/maplibre/flutter-maplibre/compare/v0.3.7...v0.3.7+1)

## 0.3.7

Thanks for everyone who contributed in this release!
@glandais, @miakh, @teamacco, @Mazen-Embaby, @fmt-Println-MKO, @BartoszStasiurka

### Features

- Requires Dart 3.13 and Flutter 3.47 or newer.
- iOS: ffigen v22, code_assets v2, objective_c 9.5

### Bug Fixes

- Android: `OfflineManager.downloadRegion` no longer leaks a JNI global
  reference per status event, which aborted the process with a global
  reference table overflow partway through a large region download.
- Android: calls on a `StyleController` whose native style was already released
  are ignored instead of aborting the process with a JNI error.
- Android: remove the ktlint Gradle plugin, which broke builds of apps that
  depend on `maplibre_android`.
- Android: add a missing proguard rule for obfuscated release builds.
- iOS: fix a crash when setting hillshade `colorArray` and `numberArray` paint
  properties.
- iOS: fix `animateCamera()` crash when called before the native view has a
  layout size.
- iOS: tear down `MLNMapView` and its gesture recognizers when the map is
  disposed.
- iOS: preserve zoom levels, attribution, raster tile size, and supported DEM
  encoding when adding tile-template sources at runtime.
- Web: `fitBounds()` no longer reuses padding from a previous camera move.

## 0.3.6

Thanks for everyone who contributed in this release!
@emanuelesenis, @BartoszStasiurka, @D3CK3R, @Mazen-Embaby, @teamacco, @lukeboyden

### Features

- Android: MapLibre Native Android 13.5
- iOS: MapLibre Native iOS 6.29
- Android: jnigen 0.17
- iOS: hooks v2, native_toolchain_c 0.19
- Android: Migrate Plugin to Built-in Kotlin
- Support for the tolerance parameter in GeoJsonSource
- Add geometry field to RenderedFeature

### Bug Fixes

- Android: fix platform views are never removed from the internal registry,
  leaking a `FrameLayout` and its native map state per map create/dispose
  cycle.
- Android: `StyleController` now releases its native style reference when
  the owning `MapLibreMap` is disposed, instead of staying technically
  usable on a torn-down map.
- Android: fix `StyleController` and several map query methods
  (`updateGeoJsonSource`, `removeLayer`/`removeSource`/`removeImage`,
  `getLayerIds`, `getAttributionsSync`, `featuresAtPoint`/`featuresInRect`)
  leak JNI global references on every call.
- Android: camera listeners no longer block the calling Java thread on
  camera events.
- iOS: fix long tab took a long time to be registered
- iOS: fix SPM package resolved bootstrap
- iOS: fix GeoJSON rendering failure in obfuscated releases
- Android: fix proguard rules for obfuscated release builds
- skip re-serializing a GeoJSON source whose layer is unchanged.

## 0.3.5

This release contains a couple of bug fixes and improvements.
Thanks to @BartoszStasiurka for his contributions in this release!

- fix: set default `maxZoom` to 22 for `RasterSource`, `RasterDemSource` and `VectorSource`.
- fix: missing export of `DownloadProgress`
- Add `deleteRegion()` to `OfflineManager` by @BartoszStasiurka
- Android: fix `onStyleLoaded()` unreliable if style not loaded immediately
- Android: fix `featuresAtPoint` causes `ClassNotFoundException` in release builds
- Android: update MapLibre Native to 13.0
- Android: update `jni` to v1.0.0, `jnigen` to 0.16.0
- Android: fix symbol icons appear smaller than on other platforms.
- iOS: update MapLibre Native to 6.25

Full Changelog: [v0.3.4+1...v0.3.5](https://github.com/maplibre/flutter-maplibre/compare/v0.3.4+1...v0.3.5)

## 0.3.4+1

### Bug Fixes

- Web: fix `addSource()` with raster and raster-dem source throws exception.
- WebView: fix `addImage()` results in image with wrong pixel ratio.
- iOS: fix `animateCamera()` causes the zoom level to jumps to the target zoom level.
- iOS: fix `onStyleLoaded()` callback is not called when style loads immediately.

### Maintenance

- Migrate website to zensical and update documentation.
- Improve pub.dev scores of packages.

Full Changelog: [v0.3.4...v0.3.4+1](https://github.com/maplibre/flutter-maplibre/compare/v0.3.4...v0.3.4+1)

## 0.3.4

This feature release introduces a complete migration of the iOS platform to FFI and experimental support for Windows and macOS has been added using with web view. 
The package has also been restructured into a federated plugin with separate packages for each platform.

### New Features

- iOS: migrate iOS to a complete FFI implementation and remove all pigeon method channel usage.
- Add experimental Windows and macOS support with a web view.
- Migrate the package to a complete federated plugin with separate packages for each platform.
- Add `padding` parameter to `moveCamera()` and `animateCamera()`.

### Bug Fixes

- Fix `padding` parameter of `fitBounds()` doesn't account for device pixel ratio.
- iOS: fix don't call `setState()` if widget is not mounted.
- iOS: fix `listOfflineRegions()` throws exception if region packs are not available yet.
- Fix gesture callbacks return incorrect screen offset, caused by incorrect device pixel ratio conversion.
- Android: fix map disposal causes sometimes a crash.
- Web: fix missing device pixel ratio adjustment on `addImage()`

Full Changelog: [v0.3.3+2...v0.3.4](https://github.com/maplibre/flutter-maplibre/compare/v0.3.3+2...v0.3.4)

## 0.3.3+2

### Bug Fixes

- Android: fix can't parse numeric array in layer properties
- Android: add missing `metadata` parameter to `OfflineRegion`

Full Changelog: [v0.3.3+1...v0.3.3+2](https://github.com/maplibre/flutter-maplibre/compare/v0.3.3+1...v0.3.3+2)

## 0.3.3+1

### Bug Fixes

- Fix `addLayer()` throws double release error on Android
- Fix `filter` cannot be parsed on Android
- Tighten version constraint for `maplibre_ios` to fix pub.dev score

Full Changelog: [v0.3.3...v0.3.3+1](https://github.com/maplibre/flutter-maplibre/compare/v0.3.3...v0.3.3+1)

## 0.3.3

This release focuses on stability improvements along with a few small enhancements. Notably, it is now possible to render a Flutter widget or canvas directly into an image and use it as a map marker without any delay.
Many thanks to @markszente and @BartoszStasiurka for their contributions to this release.

I would also like to extend my sincere gratitude to Thilko M., @oboukili, @ton-An, @YumNumm, and @smallTrogdor for helping fund the development of this package throughout 2025. Your support is truly appreciated!

### New Features

- update MapLibre Native on iOS to [6.21](https://github.com/maplibre/maplibre-native/blob/main/platform/ios/CHANGELOG.md#6210)
- update to [ffigen v20](https://pub.dev/packages/ffigen/changelog#2000), [objective_c v9](https://pub.dev/packages/objective_c/changelog#900)
- Add `padding` to `fitBounds()` on iOS.
- Render a Flutter `Widget` or `Canvas` into an image and use it as marker on the map.
- Add `sourceLayerId` to style layers for vector sources.
- Add `filter` expressions to style layers.

### Bug Fixes

- Fix iOS can't load style from file.
- Add missing `MapEventCameraIdle`, `MapEventStartMoveCamera` events on iOS.
- Fix `queryLayers()` throws exception on iOS when receiving numeric layer IDs.
- Fix `onCameraMoved()` callback returning altitude instead of zoom level on iOS.
- Fix invisible map on android when coming back from background.
- Fix double tap zoom interaction on iOS.

Full Changelog: [v0.3.2...v0.3.3](https://github.com/maplibre/flutter-maplibre/compare/v0.3.2...v0.3.3)

## 0.3.2

Maintenance release that optimizes the package on `pub.dev` and fixes a bug in release builds on Android.

### New Features

- Upgrade MapLibre Native on Android to [12.2](https://github.com/maplibre/maplibre-native/blob/main/platform/android/CHANGELOG.md#1220).
- Optimize package size on `pub.dev` by restructuring the repository.
- Upgrade `jni` / `jnigen` to ^0.15.1.

### Bug Fixes

- Fix missing proguard rules for jni/jnigen causing issues in release builds on Android.

Full Changelog: [v0.3.1...v0.3.2](https://github.com/maplibre/flutter-maplibre/compare/v0.3.1...v0.3.2)

## 0.3.1

This release brings a couple of new features and bug fixes. The android platform view creation has been migrated to Dart. Android is now completely free from method channels.

### New Features

- Add `minZoom`, `maxZoom` to layers.
- Bump MapLibre Native on Android to 12.0.+.
- Migrate android platform view creation to Dart.
- Throw exception if layer or source id already exists when adding programmatically.
- Add `aboveLayerId` and `atIndex` to `addLayer()`.
- Add `addImages()` to `StyleController` to add multiple images at once.
- Add `addImageFromAssets()` to load an image from Flutter assets.
- Add `addImageFromIconData` to add an image from Flutter icons.

### Bug Fixes

- Fix `allowInteraction` parameter in `WidgetLayer` not working on web.
- Fix pub.dev score.
- Fix `maxBounds` parameter
- Fix `linePattern` int array causing crash on iOS.

Full Changelog: [v0.3.0...v0.3.1](https://github.com/maplibre/flutter-maplibre/compare/v0.3.0...v0.3.1)

## 0.3.0

In this release, I'm blazed to finally announce support for iOS. Similar to our other platforms, iOS uses FFI to natively interop between Dart and Swift/ObjC. Checkout
the [iOS documentation](https://maplibre.org/flutter-maplibre/docs/getting-started/setup)
to get started.
A big thanks to @mhernz, @gabbopalma and @jt274 that helped with their awesome
contributions in this release!

This release introduces breaking changes. Head over to the [migration guide](https://maplibre.org/flutter-maplibre/docs/migrate/upgrade-from-v0.2.x/) to learn more on how to update your implementation.

### New Features

- **Breaking** Require Flutter 3.35
- **Breaking** Migrate from `geotypes` to [geobase](https://pub.dev/packages/geobase).
- **Breaking** Return logical pixels in events on all platforms.
- **Breaking** Add `screenPoint` parameter to `MapEventUserInput` events to show the screen coordinates in logical pixels where the user interacted with the map.
- **Breaking** Rename `rotationDuration` in `MapCompass` to `nativeRotationDuration`.
- **Breaking** Multiple `MapController` functions are now called synchronously, their `*Sync()` overloads have been removed.
- **Breaking** All declarative layers now require a `FeatureCollection`. This allows users to add properties to their layers.
- Add iOS as supported platform with MapLibre Native iOS 6.19.
- Update MapLibre Native Android to 11.13
- Load map styles from Flutter assets, a JSON string or via URI.
- Add `setStyle()`, to know when the map style has loaded, listen to `onStyleLoaded()`.
- Add support for PMTiles on the web.
- Add `androidTranslucentTextureSurface` and `androidForegroundLoadColor` to use a translucent map.
- Add `MapScalebar.units` to support imperial units in the scalebar.
- Add `featuresAtPoint()` and `featuresInRect()` to `MapController`.
- Update to `pigeon` 26.0.0

### Bug Fixes

- Fix missing export of `BearingRenderMode`
- Remove `dart:io` import to fix pub.dev WASM compatibility detection

Full Changelog: [v0.2.2...v0.3.0](https://github.com/maplibre/flutter-maplibre/compare/v0.2.2...v0.3.0)

## 0.2.2

Maintenance release and some new functionality. Thanks for your contribution in this release @jt274!

### New Features

- Migrate `requestLocationPermissions()` and `addLayer()` to use JNI
- Update `jni` and `jnigen` to v0.14
- Update `pigeon` to v25
- Migrate gradle DSL to Kotlin
- Add `LngLatBounds.fromPoints()` constructor.

...and numerous other dependencies updated in this release.

Full Changelog: [v0.2.1...v0.2.2](https://github.com/maplibre/flutter-maplibre/compare/v0.2.1...v0.2.2)

## 0.2.1

This release builds upon the long anticipated merged threads in Flutter 3.29.0 which removes the need of switching threads. Furthermore, the release contains a couple of features and new fixes.

Thanks for your contributions for this release, @felix-larsen and @pamtbaau!

### New Features

- Upgrade MapLibre Native on Android to [11.8.0](https://github.com/maplibre/maplibre-native/blob/main/platform/android/CHANGELOG.md#1180) which introduces support for PMTiles.
- Add `removePinchOnPressed` and `webRotationSpeed` as parameters to the `MapCompass` widget.
- Allow the `SourceAttribution` widget to use multiple lines for its attributions.
- Underline an attribution link for a `SourceAttribution` widget when hovered with a cursor.
- Add the parameter `allowInteraction` to the `WidgetLayer` that allows widgets to detect gestures on these widgets.
- Reintroduce awaitable `moveCamera()`, `animateCamera()` and `fitCamera()` on Android.
- Use synchronous JNI calls on Android to prevent thread hopping.

### Bug Fixes

- Fix exceptions when the map widget rebuilds a lot in a short amount of time.
- Fix `moveCamera()`, `animateCamera()` and `fitCamera()` does not ignore null parameters.
- Fix app freeze on Android using Flutter 3.29.0 caused by the merged threads.
- Fix exception when adding a RasterSource programatically.

### Misc

- Update examples and documentation.
- Set minimum Flutter version to [3.29.0](https://discord.com/channels/951867686378409984/951879268227485707/1339719764574081148) and minimum Dart version to [3.7.0](https://discord.com/channels/951867686378409984/951879268227485707/1339719747981545485).
- Use the new code formatting.
- Upgrade pigeon to 24.

Full Changelog: [v0.2.0...v0.2.1](https://github.com/maplibre/flutter-maplibre/compare/v0.2.0...v0.2.1)

## 0.2.0

This release is a collection of user affecting changes along a couple of new features and bug fixes.
Head over to the [migration guide](https://maplibre.org/flutter-maplibre/docs/migrate/upgrade-from-v0.2.x/) to learn more on how to update your implementation.

A big thanks to @gabbopalma for his contributions in this release.

### Breaking Changes

- Rename the `Layer` postfix of the more low level style classes to `StyleLayer`.
- Remove web-only map controls (ScaleControl, GeolocateControl, AttributionControl, FullscreenControl, LogoControl, NavigationControl, TerrainControl).
- Remove MapLibre Native specific User Interface options (logo, attribution, compass).
- Rename `ZoomButtons` to `ControlButtons`.
- Move style related controller calls to the `StyleController` that can be accessed via a nullable `mapController.style` field.
- Return the `StyleController` in the `onStyleLoaded()` callback and in the `MapEventStyleLoaded` event.
- An `ImageSource` now requires a static typed `LngLatQuad` object.
- Set the minimum required Flutter version to 3.27.

### New Features

- Bump MapLibre Native on Android to 11.7.+.
- Bump MapLibre GL JS on Web to version 5.
- Add `style.setProjection()` to switch to globe projection programmatically.
- Add a user location button to the `ControlButtons`.
- Bump ktlint to 0.4.19 and gradle to 8.6.1.
- Bump jni and jnigen to 0.13.0 and migrate bindings.
- Widen the gradle dependency constraints to allow patch updates.
- Add logo as pub.dev screenshot.
- Structure the API docs in topics.
- Add an internal `WidgetStateNative` for better code reuse in the upcoming iOS release.

## Bug Fixes

- Fix can't rotate with two fingers on web.
- Fix text overflow in the scale bar widget.
- Fix deprecations introduced in Flutter 3.27.

## Misc

- Enhance documentation.
- Build example app with java 21

Full Changelog: [v0.1.2...v0.2.0](https://github.com/maplibre/flutter-maplibre/compare/v0.1.2...v0.2.0)

## 0.1.2

This release adds the last missing features for Android and Web, that are were planned for now. The package will continue its ongoing efforts for stability before iOS gets added as a supported platform.

### New Features

- Add `OfflineManager` for offline maps, cache management and bulk downloading.
- Add `PermissionsManager` to check and request location permissions.
- Add `WidgetLayer` to support widgets as Markers on the map.
- Add alternative Flutter platform view options for Texture Layer Hybrid Composition, Hybrid Composition, Virtual Display.
- Bump MapLibre Native on Android to version `11.6.+`.
- Add web-only controller functions `toScreenLocationSync()`, `toLngLatSync()`, `toScreenLocationsSync()`, `toLngLatsSync()`, `getMetersPerPixelAtLatitudeSync()` and `getVisibleRegionSync()`.
- Add `MapOptions.of(context)` and `MapOptions.maybeOf(context)`.
- Add `padding` and `alignment` parameters to the `MapScalebar` widget.

### Bug Fixes

- Fix WebAssembly builds.
- Remove unused `flutter_markdown` package.

### Misc

- Add unit tests, add Android integration tests.
- Use [codecov](https://app.codecov.io/gh/maplibre/flutter-maplibre) to monitor test coverage.
- Improve file structure by using a `/platform` directory.

Full Changelog: [v0.1.1...v0.1.2](https://github.com/maplibre/flutter-maplibre/compare/v0.1.1...v0.1.2)

## 0.1.1

### New Features

- Add `controller.queryLayers()` to check what layers have been clicked.
- Add scalebar, zoom buttons, compass and attribution widgets as a unified user interface.
- Improve hash distribution
- Add `MapOptions` parameters to toggle platform specific UIs.

### Bug Fixes

- Fix `controller.getVisibleRegion()` throws exception on Android.

Full Changelog: [v0.1.0...v0.1.1](https://github.com/maplibre/flutter-maplibre/compare/v0.1.0...v0.1.1)

## 0.1.0

### Breaking Changes

- Use a "Web" prefix for all web-only controls, for example `WebGeolocateControl`.
- Rename web-only `MapOptions.controls` to `MapOptions.webControls`.
- Rename `jumpTo()` to `moveCamera()` and `flyTo()` to `animateCamera()`.
- Add `init` prefix to not modifiable `MapOptions` parameters.
- Remove click callbacks in favor of the event system.
- Bump minimum Flutter version to [3.24.0](https://medium.com/flutter/whats-new-in-flutter-3-24-6c040f87d1e4) (Minimum Dart version of [3.5.0](https://medium.com/dartlang/dart-3-5-6ca36259fa2f)).
- Can't await the end of `animateCamera()` in this version.

Read the [Upgrade Guide](https://maplibre.org/flutter-maplibre/docs/migrate/upgrade-from-v0.2.x/) for
instructions on how to upgrade.

### New Features

- Bump MapLibre Android SDK to [11.5.1](https://github.com/maplibre/maplibre-native/releases/tag/android-v11.5.1).
- Add high level `AnnotationLayer`s as easy to use annotations.
- Use [jnigen](https://pub.dev/packages/jnigen) for direct interop with Java.
- Add user location to the map.
- Check Style for Kotlin

Full Changelog: [v0.0.2...v0.1.0](https://github.com/maplibre/flutter-maplibre/compare/v0.0.2...v0.1.0)

## 0.0.2

### New Features

- Add event system to the map.
- Bump MapLibre Native on Android to version 11.5.0.
- Bump other gradle dependencies.
- Add and remove sources to the active map style programmatically.
- Add and remove layers to the active map style programmatically.
- Add `minZoom`, `maxZoom`, `minPitch`, `maxPitch` and `maxBounds` parameter.
- Add duration parameters to `flyTo()`.
- Add option to disable some or all input gestures.
- `flyTo()` returns after the animation completes or throws an exception if it has been cancelled.
- Deprecate `tilt` parameters in favor of `pitch`.
- Deprecate `onClick`, `onDoubleClick`, `onSecondaryClick` and `onLongClick` in favor of the event system.

### Bug fixes

- Fix `jumpTo()` never returns on Android.

Full Changelog: [v0.0.1+1...v0.0.2](https://github.com/maplibre/flutter-maplibre/compare/v0.0.1+1...v0.0.2)

## 0.0.1+1

- Fix urls to website and embedded screenshots
- Remove unused `plugin_platform_interface` dependency

Full Changelog: [v0.0.1...v0.0.1+1](https://github.com/maplibre/flutter-maplibre/compare/v0.0.1...v0.0.1+1)

## 0.0.1

- Initial release
- Implement map for android and web
- Add docs
