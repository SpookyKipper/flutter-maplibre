# Map API: options, events, map children, camera and queries

- **Network settings are static, on `MapLibreNetwork`, not in
  `MapOptions`.** The request transform and `offline` belong to a runtime,
  and the `OfflineManager` has a runtime of its own, so a per-map option
  couldn't reach its downloads. `useNetworkSettings()` (`network.dart`,
  shared with web) applies them to every runtime and again on each change.
  `requestTransform` is one asynchronous Dart callback that may change the
  URL and add headers, because the C API's resource transform waits for an
  answer to each request; it is set only while there is a callback, as each
  request then waits for Dart. `offline` picks the C library's network mode
  (`offline`, otherwise `automatic`, which follows the system's
  reachability). The mode is process-wide and outlives the isolate: the
  first runtime of an isolate reads it and turns `offline` true if the
  process is offline, so neither a second engine's default nor a hot
  restart leaves the setting and the process apart; later only changes are
  set. A change of one setting doesn't send the other to the runtimes
  again. Resource providers are not exposed yet.
- **Events follow the "Events" rules of the [API guidelines](../../website/docs/contributing/api-guidelines.md).** The
  former `onEvent` took a sealed event, so every new event broke the
  exhaustive switches of apps. An unsubscribed callback costs nothing:
  maps leave it out of the event mask, and the gesture detector registers
  no recognizer for it. The events follow the ffi events; per-axis camera
  events (`zoomstart`, `rotate` … in gl-js), raw
  pointer events, box zoom, `styledata` and `dataabort` are left out on
  purpose, and offline events stay on `OfflineManager`.
- **Map features are widgets in `MapLibreMap.children`; `MapChild` gives
  them the declarative parameters of `MapLibreMap`.** It is named `MapChild`
  and not plugin because "plugin" means an engine plugin of the registry
  (see `style-api.md`), which changes the engine before a map exists, while
  a `MapChild` adds to one mounted map. Layers, `on…` callbacks,
  `movements` and `gestures` of every `MapChild` are combined into one
  `MapLibreMap` (`MapLibreMapState.effectiveWidget`), which platforms read instead of
  `widget` and follow in `didUpdateCallbacks`. Their layers go after
  `MapLibreMap.layers` in tree order; input events go to the map children
  in hit-test order at the pointer (a drag to those at its start), then to
  the app; other events go to every map child in tree order, then the app.
  No map child can keep an event from others (no stop-propagation, as in
  gl-js); `preventDefault` stays on double click and drag start. Movements
  and gestures are ANDed. Map children register after a frame (post-frame),
  so their changes show one frame late. A controller-based `on<T>()` and
  feature objects were rejected as imperative; slots by kind (`controls:`,
  `plugins:`) because one feature can have layers, events and UI.
- **Popups are markers of a `WidgetLayer` with `allowInteraction`, opened
  by a layer's `onClick` and closed by `MapLibreMap.onClick`; there is no
  popup widget.** The map's `onClick` fires before the feature query of a
  layer's, so a tap on another feature closes the old popup and then opens
  the new one, and a popup widget would only add a dismiss callback to a
  marker. The docs (`annotations/widgets.md`) and the example page show the
  pattern. The globe, terrain and fullscreen buttons of
  `MapControlButtons` are callbacks with a state flag, like the tracking
  button: the app keeps the state of every toggle, since the style has no
  projection getter and fullscreen means a route or layout of the app; only
  `terrain` falls back to `StyleController.terrain`. A toggle that is on
  swaps its colors and keeps its icon, as the gl-js controls do; the
  fullscreen icon also shows what a press does.
- **`MapLibreInheritedModel` has aspects.** `MapController.of` and
  `MapOptions.of` rebuild on a new controller, options or style, or when
  rendering pauses or resumes; `CameraPosition.of` on every camera change;
  `StyleController.of` on a new style and on every notification of the
  style. Widgets that show something that moves with the camera must read
  `CameraPosition.of`.
- **The style notifies structure, not values.** `StyleLayers` notify on
  add, remove and move, `StyleSources` on add, remove and changed TileJSON,
  the `StyleController` on those and on attribution changes (platforms call
  `notifyAttributionsChanged`). Layer properties and source data don't
  notify, as apps change them every frame and every `StyleController.of`
  widget would rebuild with them. The map counts the notifications into the
  model, after the frame when they come while the tree builds (annotation
  layers change there). Only the model rebuilds for them (a
  `ValueListenableBuilder` around it), not the platform widget.
- **`MapOptions.style` is a sealed `MapStyle`** (see the API guidelines).
  Backends switch on the type instead of guessing from the string.
- **One sealed `CameraUpdate` (position, bounds, points, geometry) for
  `MapOptions.initCamera`, `moveCamera`, `animateCamera` and `cameraFor`;
  one sealed `CameraAnimation` (ease, fly) for how.** Both platforms have
  jump, ease and fly modes, so there are no platform-prefixed parameters.
  `initCamera` is null by default: null keeps the style's camera; a set camera
  replaces it as a whole, as mln-rs ignores the style camera once the camera
  changed. Fit targets are fitted before the first frame, with `cameraFor*`
  in `setUp`: points with `cameraForLatLngs` and geometries with
  `cameraForGeometry`. The ffi `CameraFitOptions` has no max zoom, so the
  fitted zoom is clamped in Dart.
- **Padding is the map's visible area, `MapOptions.padding`, and the
  camera has a `focus` instead, as in mln-rs.** The host's layout (sheets,
  the keyboard, safe areas) and the app's focal point (a location low on the
  screen) are different jobs; one camera padding made every command decide
  whose padding won. The padding applies at once, like a resize; the focus
  is an `Alignment` in the visible area and animates like the bearing.
  Fits take a `margin`, which doesn't move the focus, an optional `focus`
  and an optional `center`, the names of `CameraFitOptions`.
  `MapOptions.paddingKeep` goes to mln-rs only with a padding change, as
  mln-rs reads it only then.
- **View options that limit no camera (`centerClampedToGround`, `padding`,
  `northOrientation`, `globePanMode`, `cameraProjection`, `tiles`) apply at
  once, also before the first
  style; the camera limits wait for it** (see `_takeViewChanges` in
  `map_state.dart`). They are per-map options with the mln-rs defaults,
  except that `CameraProjection.oblique()` draws heights straight up
  (0, -1) where the C default (0, 0) draws them flat. A non-finite height
  offset is logged and keeps the map's projection, as mln-rs rejects the
  whole `setOptions` call for it.
- **`MapOptions.tiles` is one `TileLoading` class with the mln-rs tile
  settings (`prefetchZoomDelta`, `lodZoomTolerance`, `lodZoomShift`) and
  the create-time `cache` (`tileCacheEnabled`),** like the per-gesture
  classes, so `MapOptions` doesn't grow a field per tuning knob. A unit test
  compares its defaults with a new map's. On
  `WidgetsBindingObserver.didHaveMemoryPressure` every map calls
  `reduceMemoryUse`, so there is no public call for it. The map frame's
  `frustumOffset` and `constrainMode` stay internal: mln-rs's frustum offset
  only clips the drawing, which `MapOptions.padding` covers better, and the
  constrain mode follows `maxBounds`.
- **`CameraUpdate.lookAt` resolves to an ordinary camera in Dart, not to
  the C API's free camera.** It centers on the target at its altitude and
  takes the zoom, bearing and pitch from the Web Mercator offset to the eye
  (`CameraUpdateLookAtExt`, the math of gl-js
  `calculateCameraOptionsFromTo`), so it works with `animateCamera`,
  `cameraFor` and `initCamera`; `setFreeCameraOptions` only jumps, and its
  quaternion would be a second way to say the same camera.
- **`MapOptions.centerClampedToGround` is a per-map option, on by default
  as in mln-rs and gl-js.** Over terrain the core replaces every center
  altitude with the ground's, so `centerAltitude` and `lookAt` need it off
  there. An update that turned it off by itself would leave the gestures
  floating above the ground afterwards.
- **The camera limits are the ones of mln-rs: `MapOptions.maxPitch` is a
  sealed `PitchLimit` (fixed or a zoom curve), `MapOptions.bearingLimit` a
  sealed `BearingLimit`, and their defaults (`PitchLimit.standard`,
  `BearingLimit.standard`) equal the mln-rs defaults** (user decision,
  issue 741): a pitch ceiling from 0° at zoom 3 to 60° at zoom 16, north up
  below zoom 5.5. A unit test compares them with a new map's limits. The map
  state sets both before its first style loads, so they limit the style's
  camera too; the camera of a new map faces north without pitch, so that
  moves no camera. `maxPitch` keeps its name rather than a second curve
  field next to a `double`.
- **`MapOptions.textLanguage` defaults to the app's locale**
  (`Localizations.maybeLocaleOf`, then the platform's), read once at map
  creation like `localIdeographs`, since mln-rs takes it in
  `MapCreateOptions`.
- **`MapController.getNorthDirection` is the `northDirection` of the map's
  `getLocationInfo` for the frame on screen, and `MapCompass` turns by it,**
  falling back to the bearing and roll where the map draws no north (such as
  the far side of the globe). It includes registered projections, which the
  camera alone misses. A press with `rotateNorthOnPressed` resets the bearing
  and the roll, so the needle points up afterwards.
- **There are no Web Mercator helpers.** geobase's `WGS84.webMercator`
  converts the same way, and `CameraUpdateLookAtExt` uses it.
- **There is no unwrapped `toLngLat` (`latLngsForPixels` with `wrapped` false).** geobase's
  `Geographic` and `GeoBox` wrap every longitude into ±180. Bounds across
  the antimeridian follow `GeoBox.spansAntimeridian` instead: both
  `getVisibleBounds` (from unwrapped points) and `visibleBoundsFor`
  (`latLngBoundsForCamera`) go through `MlnLatLngBoundsExt.toGeoBox`.
- **The view queries of `getLocationInfo` and `worldPointsForLatLngs` are
  synchronous controller members for the frame on screen:** `isOccluded`
  (the `occluded` field, globe only, false on a flat map) and
  `toWorldPoints`/`toLngLatsFromWorldPoints` (world square as an `Offset`,
  wrapped back like `toLngLats`). `isFullyLoaded` is the `fullyLoaded` of
  the latest map snapshot, not of the frame on screen. `getVisibleRegion`
  returns the wrapped corners as `VisibleRegion` with the far/near names of
  the Android SDK; it has no polygon ring, since wrapped longitudes break a
  ring across the antimeridian.
- **`getVisibleRegion` and `getVisibleBounds` share `_visibleArea`, which
  moves pixels that show no map to the edge of the map,** since mln-rs
  converts a pixel above the horizon or beside a globe to a coordinate it
  doesn't draw there. A pixel shows the map if pixel → coordinate → pixel
  round-trips within 1 px, checked for all pixels of a step in one batch.
  The fast path, all four corners on the map, takes two conversion calls.
  Otherwise a corner bisects along its side, else the top or bottom edge
  (a roll can put a whole side in the sky), else towards the center, and
  `getVisibleBounds` also bisects rays from the center to 32 points around
  the border, so that it reaches the far limb of a pitched globe, which the
  corners miss. `getVisibleBounds` is the box of the unwrapped points.
  `visibleBoundsFor` (`latLngBoundsForCamera`) differs on a pitched flat map,
  see `ffi-gaps.md`.
- **`isCameraMoving` is the state between `onCameraMoveStart` and
  `onCameraMoveEnd`, not the map snapshot's flags,** so both always agree.
- **The camera events carry `movements`, the union of the
  `CameraChangePartFlag` parts of the move's `mapCameraWillChange` and
  `mapCameraDidChange` events,** so `onCameraMove` and `onCameraMoveEnd`
  tell what the gesture changed so far rather than in that one step (a
  pinch reports zoom in one step and rotate in the next). They stay a field
  next to `reason`, not a payload of a sealed reason, so code that reads only
  the reason is unaffected. Commands report no parts, so the set is empty
  unless the reason is a gesture.
- **`MapOptions.boundsAnimation` is a `CameraAnimationEase?`, and null
  sends a duration of 0 to turn mln-rs' bounds animation off.**
  `MapOptions.styleTransitionCurve` is a Flutter `Cubic`, sent as the
  `transitionEasing` unit bezier. mln-rs eases only into the limits of the
  `setOptions` call that carries the animation, so the bounds animation goes
  with every call that sets the limits, except the first, which sends 0 so
  that a new map doesn't ease into its initial limits. Curves of both
  compare by control points (`Cubic` has no `==`), see `CameraAnimation`.
- **`animateCamera` returns `completed` or `cancelled`.** The outcome comes
  from the ffi `endHandler`, but a gesture, `moveCamera` or `stopCamera` is
  marked as cancelled in Dart, since the ffi counts a later camera write as
  completed. Projection names stay `toScreenLocation`/`toLngLat` (as in
  maplibre-compose and the Android SDK); `project` would clash with
  `MapProjection`.
- **Bounds are geobase's `GeoBox`, and only the geobase types of the API are
  re-exported** (`show` lists in `maplibre` and
  `maplibre_platform_interface`). Backends import other geobase types from
  geobase directly.
- **Feature queries are async on every platform, and there is no
  `queryLayers`.** The C API only queries asynchronously, and its features
  carry their source and source layer but not their style layer, so
  `RenderedFeature` has `sourceId` and `sourceLayer`, and layer membership is
  queried with `layerIds`. Since 0.202610.3 query results also name their
  style layer, `RenderedFeature.layerId`. The webview's `*Async` overloads went with the
  webview package.
- **One `queryRenderedFeatures(QueryGeometry, {layerIds, filter})`, like
  the C API.** `QueryGeometry` is sealed: `.point`, `.rect`,
  `.line` (the C API's screen line string) and `.viewport`. The C API has no viewport geometry, so `.viewport` queries a
  box of the map's extent. `filter` is a typed `Expression<bool>`, the
  type of layer filters. `RenderedFeature.geometry` is a geobase `Geometry`,
  parsed from the GeoJSON that both platforms report, like sources and
  offline regions. `querySourceFeatures(sourceId, {sourceLayer, filter})`
  takes one source layer and passes it as the C API's list. A missing
  source returns no features.
- **`MapOptions.localIdeographs` is a `bool`, on by default, as gl-js and
  MapLibre's iOS and Android SDKs draw CJK locally by default.** It is the
  map option `localIdeographsEnabled`, which draws CJK with the system's
  fonts that the platform's font matcher picks (after the `fallbackFonts`,
  and only with `systemFonts`); it takes no font names, as
  the C API takes font files, not families. Without it, glyphs that fail to
  load still come from the system's fonts.
- **`MapOptions.fallbackFonts` (a list of `FontFace(url, unicodeRange)`)
  and `MapOptions.systemFonts` (`bool`, on by default) are the
  `MapCreateOptions` `fallbackFontFaces` and `systemFontsEnabled`, read once
  at map creation.** `FontFace` mirrors a font face of the style spec's
  `font-faces`, with `unicodeRange` as its list of CSS ranges, and is sent as
  that JSON. `FontFace.asset(key)` names a Flutter asset, which the plugin
  turns into a URL (see `ffi-gaps.md`), as shipping a font with the app is
  the main use. The conversion splits comma lists, as a CSS value is one,
  and throws an `ArgumentError` for a value that is no range, as the C API
  fails the whole map creation with a vaguer error; the constructors stay
  `const`, so they can't check it. They stay flat options next to
  `localIdeographs` and `textLanguage`, which are read once too.
- **An app drives the camera through the named constructor
  `MapLibreMap.withCamera(camera: …)`, not an optional `camera` parameter of
  the default constructor.** The user found a parameter too prominent for an
  edge case (flutter_map as root, syncing maps, custom gesture layers). Each
  new camera is applied in `didUpdateWidget`, so it reaches the map while the
  widget builds: native submits it without waiting
  (`discarding.updateCamera`), and `CameraPosition.of` still follows the frame
  on screen. Web does the same. The gestures
  don't move the camera while it is set (movements are none); the
  controller still can, until the next change. Presenting frames in build
  through one texture per ring slot would close the remaining one-frame race
  on native, but changes how every map presents, so it is not done.
- **Global state values are declarative, `MapOptions.globalState`; the
  style's `state` defaults and the merged result are read on
  `StyleController.globalState`.** The values are app state, toggled with
  `setState`, and should outlive a style switch. So there is no imperative setter (a widget parameter has
  no controller method for the same thing). `StyleGlobalState` sends only the
  keys that changed; a removed or null key goes back to the style default,
  which Dart sends itself as it knows the defaults from the style JSON
  (the C API is not documented to reset on null). Each newly loaded
  style gets every value right in its load callback, before the style JSON
  is read, so its first frames already use them. A map can keep global
  state across a style switch, so the new style also resets the keys that the previous
  one set and the options no longer have, once its defaults are read.
- **The log is static, `MapLibreLog.onMessage`.** The C library's log callback belongs to the
  process, so the log is static like `MapLibreNetwork`, and native clears
  it only when its own isolate set it, so that an engine without a callback
  keeps another engine's. `MapLogCategory` follows
  the C library's log events; an unknown event is `general`, and a new
  value is not breaking, as apps get one message at a time. Left out: the
  map's `getRenderCapabilities` (it describes how the plugin moves
  frames, nothing an app can act on). No API is only on web: a feature that
  mln-rs lacks is left out, see `ffi-gaps.md`.
- **`MapController.takeSnapshot()` captures what the map shows, each
  platform in its own way; every platform implements it and the shared state
  holds no default.** The native state wraps its `Texture` in a repaint
  boundary and draws that boundary with `toImage`, so a capture is the frame
  on screen, without the widgets over the map, and needs no second render
  and no new C API. The boundary is a `RenderRepaintBoundary` subclass that
  tells whether it painted, because `toImage` needs the layer that painting
  leaves behind and `debugNeedsPaint` answers that in debug builds alone,
  where a release build would reach `layer!` and throw. A map that has yet
  to paint, or has no size, gives null there, since waiting for a frame
  would deadlock a caller that drives the frames itself, such as a widget
  test. Flutter cannot rasterize a web map, whose canvas is outside its
  layer tree, so the web renderer asks for a repaint and copies the canvas
  in the task that drew that frame, before the browser shows it: the canvas
  keeps no drawing buffer, and a map attached to a web canvas can't read
  its frames back. A
  default implementation in `MapLibreMapState` would have wrapped every map
  in a repaint boundary, including the web maps that never draw one, so
  there is no default.
- **`MapSnapshotter.takeSnapshot()` renders a style without a map on
  screen: a static map (`MapMode.static`) of a runtime of its own on an
  `offscreen` target, `requestStillImage`, then `readTexture`, encoded to
  PNG like `takeSnapshot`; the map and runtime are released after each
  call.** It is the same path on every platform, web included, and needs
  no Flutter texture and no plugin code: the offscreen target is the one of
  the CPU readback fallback, on the device that the maps on screen use
  (Android's OpenGL ES device, the Vulkan device on Flutter's GPU on
  Windows and Linux, the system's Metal device on iOS and macOS, the
  library's own WebGL2 context on web). A static, one-shot call rather than
  a snapshotter object that keeps its map: nothing to dispose, and
  `requestStillImage` waits for every resource, which a kept map would
  only save the cache lookups of. The runtime goes through
  `createRuntime`/`useNetworkSettings` like a map's, so `MapLibreNetwork`
  applies. Failures of the C API become a `MapSnapshotException`, so apps
  catch no platform type; so do style JSON that fails to parse and a
  missing asset, which fail the style as a URL that fails to load does,
  so one exception type covers a style that can't be used. Resources other
  than the style that fail (tiles, glyphs, sprites) are left out of the
  image, as on a map on screen. **A `timeout` (30 s by default) bounds the
  wait for `requestStillImage`:** a request that never answers would
  otherwise keep the future, the map and the runtime alive forever, and a
  `.timeout()` of the app can't release them; releasing the map cancels the
  still image. The device comes from `mapGpuDevice()` of
  `map_renderer.dart`, the one the platform's frame targets use, and on web
  the runtime from `createWebRuntime()`, the one of the renderer. The hook
  takes the resolved `Locale` (the platform's by default, as there is no
  `BuildContext`), which `LocaleExt.toMln()` converts as for a map. The readback is an unmodifiable view, which the
  web renderers fail to decode without calling back, so the rows are
  always copied into a buffer of their own first.
