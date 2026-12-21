# Style API: sources, style layers, expressions and images

- **GeoJSON data is a sealed `GeoJsonData`: geobase objects
  (`.featureCollection`, `.feature`, `.geometry`), decoded JSON (`.json`) or
  text (`.text`).** The raw forms skip building geobase objects for large
  data. Decoded JSON goes to the C API (text is decoded in Dart first).
  `updateData` diffs and `getData` are not exposed, as the C API has
  neither. Nor are the GeoJSON source's `filter`, `generateId` and
  `promoteId`: MapLibre Native ignores them (checked on Linux, both in the
  source JSON and on data updates).
- **Clustering is an optional `GeoJsonCluster` on `GeoJsonSource`, not a
  separate source type.** Sources are immutable data, so the cluster queries
  live on `MapController` next to the other queries, which call the typed
  cluster queries of the map (`getClusterFeatures`).
- **`setProjection` takes an `Expression<MapProjection>`**, the projection
  definition of the style spec, so a style can interpolate projections by
  zoom. `MapProjection` is a `StyleEnum`. The C API's `ProjectionMode` (axonometric, skew) is a render
  transform, not a projection, and is not exposed.
- **`setTerrain` takes a `StyleTerrain` value or null**, imperative like
  `setProjection`, as the terrain is a root property of the style, written
  with `setStyleRootProperty('terrain', …)` (null resets it).
- **Image options are a shared `StyleImageOptions` next to `pixelRatio`**,
  which stays its own parameter because `addImageFromCanvas`,
  `addImageFromIconData` and `addImageFromWidget` derive it. Their option
  positions are logical pixels and are scaled to image pixels, like their
  sizes; the other methods take image pixels.
- **Expressions are a sealed `Expression<T>` of `Literal`, `Call` and
  `RawValue`, with static members and extensions, and layer properties take
  them directly.** The design is in issue #72: `T` is what it evaluates to,
  numbers are `num` because generics are covariant, overloads are extensions
  on the receiver type, and keyword clashes are renamed. `==` compares
  `toJson()` deeply. `RawValue` is an addition for what a style holds but
  `Call` (a list) can't: legacy function objects and colors the reader doesn't
  know, such as extended CSS names. They read back unchanged.
- **`Expression.evaluate` is async and runs in mln-rs
  (`StyleExpressionHandle`) on every platform, through
  `MapLibrePlatform.evaluateExpression`, without a map.** A Dart evaluator
  would be a second implementation of the spec. It is async because web
  loads the runtime first; native evaluates at once. A non-nullable `T` sets
  the expected type (lists as arrays of their item type, `Offset` as an
  array of two numbers), and the JSON result reads back as `T` strictly
  (colors from `rgba`, never an `int` rounded or a list from one value);
  other types, such as spec enums, need `cast<Object?>()`. The camera is
  an input, and the tile of `within` and `distance` is the one at `zoom`
  that holds the feature's first position, as on the map. Every call parses the
  expression anew and disposes the handle, as a cached handle would need a
  lifetime the API doesn't have. `getInfo` (zoom or feature constant) is
  left out until a use asks for it. The web binding lists
  `StyleExpressionHandle` in `tool/codegen/mln_web.py`.
- **`StyleLayer` subclasses are generated from the style spec by
  `tool/codegen/style_layers.dart`, and the generated Dart is committed.**
  The API of the generated layers is in the [API guidelines](../../website/docs/contributing/api-guidelines.md); transitions
  have typed properties too (`colorTransition`). Property names and JSON
  stay inside the package, except for `Expression.raw` and
  `StyleLayer.fromJson`/`toJson`, which also keep what a newer style spec
  adds. Setters can be synchronous because the state is in Dart.
  Layers keep only style JSON privately, and
  getters decode it on read, so what a style holds round trips unchanged and
  anything but a literal stays an `Expression.raw`. A literal list goes to the
  map in the plain form of the spec, without `literal`, which every property
  accepts. Colors are written as `#rrggbb`, or `rgba()` when translucent, as
  MapLibre Native's parser doesn't read hex with alpha.
- **A layer object on a map sends each change of its setters** (it is its
  own controller, see the API guidelines), fire-and-forget and in order
  (`MapHandle.setStyleLayerProperty`, which also takes `filter`,
  `minzoom`, `maxzoom` and `visibility`).
  Removing the layer or replacing the style detaches the object.
- **Every style change that returns no future (setters, feature state,
  light, global state, transition, terrain, projection) still uses the
  awaited form of the C API command, and logs a rejection to `MapLibreLog`
  (category `style`).** The `discarding` form would drop the failure, and
  nobody else can see it. This includes the commands inside a change such
  as replacing the tiles of a source. Structural changes (`add`, `remove`,
  `move`, source updates) return the command's future instead, as
  maplibre-compose does for its suspend calls. The awaited form costs about
  17 µs per call on the UI thread against 2.6 µs for `discarding` (a
  `Completer`, a `StackTrace` and a delivery callback, measured with 20,000
  `setLayerProperty` calls), so 100 animated properties a frame take about
  1.7 ms. That is accepted for seeing the failures; ask mln-rs for a
  discarding command that still logs its failure if it becomes a problem.
- **`StyleController.layers` and `sources` are own classes, not a `Map` or
  `List`, served synchronously from a cache behind a `StyleBackend` that each
  platform implements.** The cache and the argument checks are in
  `maplibre_platform_interface`, so both platforms behave the same and unit
  tests run against a recording backend. On style load the map runs one
  `getLoadedStyleJson` query; after that every
  change goes through this API. Changes apply to the cache at once and are
  undone if the map rejects them. What a TileJSON adds to a source comes in on
  source changes (`applyTileJson`) and is kept apart from the source as
  specified, so that an update doesn't carry it over.
- **`StyleController.batch` wraps its synchronous callback in a command
  group, ended in `finally`, and returns the future of the group's end.**
  Commands run in order, so it completes once the map made every change of
  the batch: the way to await setters, which as Dart setters can't return a
  future. `AnnotationManager` uses it, so one rebuild shows in one frame.
- **Style images have a size in logical pixels that the package keeps the
  same on every platform and screen.** `addImage` takes a `pixelRatio` of
  image pixels per logical pixel, 1 by default as in MapLibre GL JS, and
  passes it to `StyleImageOptions`.
  The canvas, icon and widget helpers take logical sizes, render at the
  device pixel ratio and pass it on, so callers never scale by it.
- **`getImage` returns straight RGBA**, as gl-js does; the premultiplied
  pixels of the C API are unpremultiplied. `updateImage` checks the size and
  keeps the image's pixel ratio and options (it reads them back, as the C
  API replaces the image).
- **`resolveStyleImage` is awaited before `onStyleImageMissing`**, which
  then only reports images that are still missing. It is on `MapLibreMap`
  only, not on `MapChild`. Tiles ask for images before the style
  controller exists and, after a style change, while it still belongs to
  the replaced style (no controller is handed out while the new style is
  read), so the resolver awaits the controller of the loading style. The
  runtime may repeat the event, so one resolve runs per style and image id
  at a time and the other events are dropped; the first event reports the
  image if it is still missing. An image of a style that was replaced while
  it resolved is not reported: the map checks that the style is still its
  own.
- **Animations change paint, not data.** The animation page adds its path
  once and moves a `step` on `line-progress` in `LineStyleLayer.gradient`. A GeoJSON
  update per frame re-encodes the data in Dart, parses and indexes it on the
  UI thread (`geojsonSourceDataCreate` is synchronous) and re-tiles the
  source; a paint change does none of that.
- **An image source changes its image with `updateImageUrl`,
  `updateImageBytes` and `updateImageProvider`, one per `ImageSource`
  constructor, and keeps its corners.** The cache holds the new source
  before the call returns and goes back to the old one if the image fails
  to decode; a URL completes once the map takes it, and a failed load
  throws nothing (the map keeps the old image, the cache the URL);
  native decodes on the UI isolate and hands premultiplied pixels to
  `updateImageSource`, and a newer image wins over one still decoding. A
  `ui.Image` variant was left out: a source would hold an object the app
  disposes.
- **`GeoJsonSource.synchronousTiling` is set with `setStyleSourceOptions`
  right after the source is added, and is no style JSON.** A source read
  back from a style has it off. If the call fails, the source leaves the map
  again, as the collection drops it. `promoteId` is read only in its string
  form; the object form names source layers, which GeoJSON has none of.
- **`StyleController.setPlacementTransitions` mirrors the C API's
  `StyleTransitionOptions.enablePlacementTransitions`.** The map keeps the
  style's transition duration and delay, and fades over the style's
  transition duration. A newly loaded style has them on again.
- **Feature state is set on `StyleSources` with a `FeatureRef`, fire-and-forget,
  and read back synchronously from a cache in Dart.** It belongs to a source
  and goes with it, so it is imperative like the source and not a widget
  parameter, and hover changes it on every pointer move. The map keeps no
  feature state that the app didn't set, so the cache (merged per feature,
  dropped with the source and the style) is the whole state; reading it from
  the C API would be async. `clearFeatureState` is its own method because
  removing a key needs a feature id. The collection checks the source and the
  source layer (vector sources need one, GeoJSON takes none); a missing source only warns in debug
  builds, as a hover callback can race the removal of its source. Any id
  works (`FeatureIdUintValue` and friends). The state goes with
  `updateTiles` and `updateTileJsonUrl`, as the map adds the source again.
- **The light and the sky are generated `StyleLight` and `StyleSky`, each
  its own controller like a style layer, on `StyleController.light` and
  `sky`.** They are part of the style document, so they are read from the
  style JSON on load and reset with a new style. They share
  `_StyleRootProperty`, and the generator writes both from the spec with
  one method. Every change sends the whole root property
  (`StyleBackend.setRootProperty`, which also sets the terrain), so a
  removed key is sent as its spec default (generated into the class) or,
  for a transition, as `{}`.
- **`StyleStateMixin` holds the light, the sky, the terrain, the global
  state and the transition for the style controller.** None of it is platform specific; the
  platforms call `loadStyleState`, `applyGlobalState` and
  `markStyleStateReplaced`, so `StyleGlobalState` has no public method that
  changes the map.
- **`StyleController.transition` is the style's default transition, a
  `StyleTransition` read from the style JSON.** It sets
  `StyleTransitionOptions` with `enablePlacementTransitions` null, which
  keeps what `setPlacementTransitions` set. `setPlacementTransitions` stays a method of its
  own, as folding it in would break the 0.4 API.
- **Source types served from Dart are registered once, globally, on a
  static `MapLibreRegistry` that every runtime gets, built lazily before
  the first map or `OfflineManager` and closed after that.** mln-rs
  registers source types on an immutable registry that a runtime takes at
  creation, and a registration lives for the process, so a static registry
  matches the engine (as in maplibre-compose) and per-map registries would
  only add runtimes that can't share a cache of source types. Adding a type
  later throws a `StateError` instead of silently missing the running maps.
  Without source types the runtimes use the default registry. The
  registrations hold callbacks of the UI isolate's delivery queue, so a hot
  restart, a new isolate with fresh statics, builds a new registry; the old
  one is unused. The names follow mln-rs: `SourceType` (`.geometry`,
  `.raster`, `.rasterDem`, its `PluginSourceTypeOptions`), `PluginSource`
  for a source of such a type, `TileRequest` and `TileResponse` (its
  `PluginTileResponse`, with `.image` for `encodedImage`), and
  `StyleSources.invalidateTiles` with a `SourceTileSelection`
  (`MapHandle.invalidateSourceTiles`). A `PluginSource` keeps the rest of
  its source JSON in `options`, which each `TileRequest` carries, so one
  type serves sources with different settings. `addSourceType` checks
  what mln-rs rejects (zooms, `int` like the source JSON, from 0 to 32 with
  the minimum not above the maximum; `tileSize` a power of two from 1 to
  8192) with an `ArgumentError`, so the mistake shows at the call in
  `main` and not at every map; a registry build that fails anyway throws
  the same error at every later map without building again.
  `PlatformRegistry.loadTile` checks in Dart that the answer fits the
  kind, for a clear error; the failure goes to the map as a tile error,
  which the map logs. `TileRequest.isCancelled` is only a hint and a
  cancelled request is still answered, because a cancel names no map
  ([ffi-gaps.md](ffi-gaps.md)); a map ignores an answer to a request it
  cancelled.
- **Engine plugins are `MapLibrePlugin` subclasses that plugin packages
  ship, added with `MapLibreRegistry.addPlugin` like source types and loaded
  with `RegistryBuilderHandle.loadPlugin` from their entry point.** The
  entry point is the address of the plugin's `export_plugin!` function
  (`Native.addressOf` of an `@Native` declaration of the package's code
  asset), so apps need no per-platform loading code; null means the app
  doesn't contain the plugin, and `isAvailable` tells the app so. A plugin
  that fails to load is logged and left out instead of failing the
  registry, so the map runs without its layers. `layerTypes` maps the
  plugin's layer types to `PluginStyleLayer` subclasses, which
  `StyleLayer.fromJson` uses, so `layers.get<T>` finds them; the subclass
  reads and writes typed properties through `property` and `setProperty`
  (`num`, `String`, `bool`, `Color`). First-party mln-rs plugins are not
  bundled with `maplibre`; each plugin package holds its own crate
  (`maplibre_debug` is the first), see `build-ci.md`.
- **What only platforms need of the registry (`build`, `isBuilt`, the
  source types, the plugins, the plugin layer types, marking a plugin that
  failed to load, `loadTile`, marking a request cancelled) is on
  `PlatformRegistry`, which `maplibre` doesn't export, so the app API is
  `MapLibreRegistry.addSourceType` and `addPlugin`.** `@internal` would warn in
  `maplibre_native`, a different package, and the class shares the
  private state of `MapLibreRegistry` and `TileRequest` as parts of the
  source library.
