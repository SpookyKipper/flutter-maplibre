# Annotation layers

- **One internal `AnnotationManager` per map, not per style, keeps the
  layers of `MapLibreMap.layers` (#674).** It holds their definitions and
  features in Dart whether or not a style is loaded, adds their sources,
  style layers and images to every style that loads (`attach` after
  `onStyleLoaded`, so anchors can name layers the app added there), and
  forgets them with the old style (`detach`). Before, the platforms dropped
  the manager on every style load, and an app re-added its marker images in
  `onStyleLoaded`.
- **A rebuild matches layers like `Element.updateChildren`: by `Layer.id`,
  or else the next unmatched layer of the same `runtimeType` in list
  order.** Matched layers keep their style layer and source and get only
  what changed (`StyleLayer.updateFrom`, compared by JSON, and the source
  only when a copy of the features differs); a layer is re-created only when
  its type or source changes. The style layer and the source share the id.
  Without `Layer.id` it is generated once, on first mount, as
  `maplibre-<style layer type>-<n>` per map, never from the list index, so
  that inserting a layer doesn't rename the others. The type comes from the
  style layer, not `runtimeType`, which dart2js minifies in release builds.
  `Layer.id` must not start with `maplibre-`, and a generated id that a
  newly loaded style already uses gets the next number instead of leaving
  the layer off that style. `update` is the only way in: an imperative
  API (id-keyed add, move, remove) waits for a public design.
- **The manager is split by job (#680 review):** `annotation_manager.dart`
  matches the list and coordinates; `annotation_placement.dart` is the pure
  `placeLayers` (style ids and anchors in, add and move steps out, table
  tested in `annotation_placement_test.dart`); the parts
  `annotation_images.dart` (ref-counted images, `_ImageState` loading,
  ready, failed) and `annotation_drag.dart` (the overlay, `_DropState`
  dragging, dropped, saved) hold the other two.
- **The list is the draw order, and `Layer.anchor` (top, bottom, below or
  above a style layer, after maplibre-compose's `Anchor`) groups layers.**
  Each group keeps list order; `placeLayers` walks a group from the top down and
  moves (`StyleLayers.move`) or adds a layer only when it is out of order or
  out of its anchor's region, so a rebuild usually makes no calls. Top and
  bottom mean above or below every layer that is not in the group. An anchor
  that names a layer the style lacks, or a layer of the list, falls back to
  the top with a debug warning, and is retried on every rebuild. The
  manager also places the layers again in a microtask after the app adds,
  moves or removes a style layer (`StyleOwner.layoutChanged`), so a
  divider layer added after an await in `onStyleLoaded` needs no rebuild.
  A `.below(x)` or `.above(x)` group must sit right next to `x`.
  `.belowWhere(test)` and `.aboveWhere(test)` (#767, after
  maplibre-compose's `Anchor.Below(predicate)`) resolve to `.below` the
  lowest or `.above` the highest style layer the test accepts, not counting
  the list's own layers, on every placement, so they follow style loads and
  layout changes; `placeLayers` only sees resolved anchors. Without a match
  they go on top or at the bottom (as maplibre-compose) with a debug
  warning, except `.belowLabels()`, as a style without labels is normal; a
  throwing test is reported and goes on top. Each anchor problem is
  reported once per layer until it goes away. `.belowLabels()` is
  `.belowWhere` of the first `SymbolStyleLayer` that sets `text-field`:
  icon-only symbol layers such as Liberty's one-way arrows sit among the
  roads, below bridges and buildings.
  The tests compare by identity, as Dart has no other equality of
  functions. Taps,
  hovers and drags pick the layer drawn on top by its index in
  `style.layers`, not in the list.
- **The style layers of the annotations are protected in
  `StyleController.layers`.** `remove` and `move` of them throw a
  `StateError`, and their setters warn once in debug builds, unless the
  manager makes the change itself (`StyleOwner.isWriting`); the next
  rebuild would undo it otherwise. Writes to their GeoJSON sources warn
  once in debug builds. Both collections ask one internal interface,
  `StyleOwner` (`lib/src/style/style_owner.dart`: `ownsLayer`,
  `ownsSource`, `isWriting`, `layoutChanged`), which the manager implements
  and sets with `setStyleOwner`; they keep no ids or counters of their own
  and don't name `MapLibreMap.layers` except through `StyleOwner.name`.
  The setter of each collection is a top-level function that `style.dart`
  hides from the public API.
- **`MarkerLayer.icon` is the only image parameter of a marker layer: a
  sealed `MarkerIcon` (icon data, asset, bytes, `ImageProvider`, the id of
  an image the style has, or an expression that picks one per feature).**
  The manager adds each image it draws once per style, keyed by the icon's
  `==`, as `maplibre-icon-<n>`, counts the layers that show it, removes it
  after the last, and re-adds it after a style load. When `icon` changes,
  the style layer keeps the old image until the new one is on the style, so
  the markers don't disappear while it loads. It writes the
  symbol layer's `icon-image` for every kind of icon (user decision on #680:
  one sealed parameter instead of `icon` plus `iconImage`).
- **Annotation layers take `Expression<T>` for their style fields, with const
  `.literal` defaults, and pass them on to their style layer.** That allows
  per feature styling and keeps the layers `const`. `==` works as expressions
  compare deeply. Colors keep their alpha in the CSS color, so `opacity` is a
  field of its own that multiplies it.
- **`WidgetLayer` reads how the map draws the ground at each marker from
  `toScreenLocations` of the marker and of short steps east and north of
  it,** instead of from the camera's bearing and pitch. The steps give the
  bearing, pitch, roll and the curve of a globe on every platform, and a
  mirrored pair (east left of north) marks the far side of a globe and
  ground behind the camera. Platforms raise `viewRevision` when screen
  locations move while the camera stays (a new projection or size), so
  widgets that depend on the camera rebuild.
- **`WidgetLayer` builds only the markers that show: it leaves out a marker
  whose location lies on the far side of a globe, or whose `size`, turned
  by its transform around its alignment, lies wholly outside of the map.**
  The map's size comes from the layout constraints, and the map clips its
  children to it, so a marker partly on the map always stays. A marker
  hides by its location on the far side, as in gl-js, even if an upright
  widget would reach over the horizon. A left-out marker leaves the tree,
  so that markers off the map cost no build, layout or paint, and loses
  its state; each marker is keyed by its index, so the others keep theirs.
  User decision (2026-12-08): drop them rather than keep their state with
  `Offstage`, which would still build and lay out every marker.
- **Clusters of `MarkerLayer` and `CircleLayer` (`Layer.cluster`, a
  `LayerCluster`) are clusters of their GeoJSON source, drawn by two more
  style layers, `<id>-cluster` (circles) and `<id>-cluster-count` (labels),
  that the manager owns with the layer (#612).** The engine clusters, so
  `getClusterExpansionZoom` and `getClusterLeaves` work on the layer's
  source, and a tap on a cluster zooms to its expansion zoom unless
  `LayerCluster.onClick` is set. The layer's own style layer gets
  `!has point_count` added to its filter. `placeLayers` places the cluster
  layers as members of the layer's anchor group right above it, so they need
  no placement of their own. A source can't change its cluster options, so
  a change of them replaces the source and the three style layers; a change
  of the cluster style only updates the properties. The style fields are
  expressions on `point_count`, instead of a builder of paint values.
- **`WidgetLayer.cluster` (`WidgetLayerCluster`) groups widget markers in
  Dart, by their screen locations on every build** (`clusterOffsets` of
  `marker_cluster.dart`: greedy in list order, each unclustered marker takes
  the unclustered ones within `radius` around it on a grid of cells of that
  size, so a build stays linear). Widgets aren't in a source, so the engine
  can't cluster them, and screen distance also covers pitch and globe. A
  marker on the far side of a globe joins no cluster, and a cluster is
  culled by its `size` like a marker (see above). A cluster widget sits
  above the markers in a `SharedPointer`, which hit-tests it and lets the
  map behind it hit-test as well: a tap goes to the cluster's tap
  recognizer alone, which wins the arena's sweep (the map gets the release
  only when it wins, see `gestures.md`), and a drag that starts on it pans
  the map. A tap fits the camera to the cluster's bounds by default, or
  zooms in by 2 on markers at one location. The cluster's `point` and
  `bounds` unwrap the longitudes around its first marker, as the map draws
  them, so a cluster across the antimeridian gets bounds with an east less
  than the west.
