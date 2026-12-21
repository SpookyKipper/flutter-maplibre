# Gestures

- **Two options decide what gestures do: `MapOptions.movements`
  (`MapMovements`: `pan`, `zoom`, `rotate`, `pitch`) and `MapOptions.gestures`
  (`MapGestures`: `drag`, `pinch`, `scrollWheel`, ...), all on by default.** A
  gesture moves the camera only along the movements that are on. Grouping
  gestures by movement didn't fit, because a two-finger pinch pans, zooms and
  rotates, and a right-button drag rotates and tilts; the user wanted the two
  kinds of switch in separate options. Min/max options can't replace the
  movement switches: there is no bearing limit, and limits also clamp the
  camera that the app sets. The model is the one of maplibre-compose, whose
  `MapInteractions` allows the `pan`, `zoom`, `rotate` and `pitch` movements
  and whose `InteractionBindings` bind inputs that can't enable a disallowed
  movement. The input names are Flutter's (`pinch`, `scrollWheel`,
  `doubleTapDrag`) rather than Compose's (`transform`, `scroll`,
  `tapDrag`), and `secondaryDrag` matches `onSecondaryClick`. Both
  options become the options of the map's gesture recognizer
  (`MapGesturesExt.toMln`); only the eases of discrete deltas keep the
  recognizer's defaults. A new gesture is a new optional field, not a
  breaking change; a new mode is a new subclass and constructor of
  `MapGestures`.
- **Each `MapGestures` field is a const options class of its gesture
  (`PinchGesture`, `TapZoomGesture`, …), and `null` turns the gesture
  off**, as in mln-rs, whose recognizer takes options per gesture
  (`GestureDragOptions`, `GesturePinchOptions`, …). The user chose this
  over flat `bool` switches with the tuning beside them, so that an option
  can't be set for a gesture that is off. The defaults equal what
  `gestureResolveOptions()` reports, checked by a unit test. The fields
  follow the Flutter input, not the mln-rs grouping: `secondaryDrag` sets
  the rotate fields of the mln-rs drag, `twoFingerDrag` the pinch pitch.
  The scroll wheel and keyboard options are the detector's own, because the
  detector does those steps itself. `MapChild.gestures` only turns
  gestures off; the options of the map's own `MapOptions.gestures` stay.
- **The glide after a release is `MapOptions.momentum`, a `CameraMomentum`
  with an `AxisMomentum` per axis (friction, curve or none), as in mln-rs,
  where it is camera behavior of the map, not of the recognizer.** The
  Dart defaults (`AxisMomentum.standardPan`, …) equal the mln-rs defaults,
  which a unit test compares with a new map's, so the map state sends the
  momentum without reading the map's snapshot first.
- **Elasticity, detents and notches are `MapOptions` too
  (`CameraElasticity`, `CameraDetents`, `CameraNotches`), with `null` or
  an empty list for an axis that is off, and the mln-rs defaults, which a
  unit test compares with a new map's.** They are camera behavior of the
  map in mln-rs, like the momentum. A notch reports
  `MapLibreMap.onCameraNotch`; the map asks mln-rs for the event only while
  a callback is set.
- **Drags are map events, and annotation layers build feature dragging on
  them (#544, #151).** `MapGestureDetector` reports `onDragStart` (where the
  pointer went down), `onDrag` and `onDragEnd` for one-finger and
  primary-mouse drags, also while panning is off. While anything listens to
  drags, a press goes to the recognizer with the drag action `defer`: once
  it crosses its slop, the recognizer holds it and reports
  `GestureEventDragPending`, the detector calls `onDragStart`, and when that
  returns, or its `Future` completes, it answers with a
  `GestureInputDragDecision`: `none` if `MapEventDragStart.preventDefault()`
  was called, otherwise `pan`, from which the map catches up from where the
  pointer went down. As with double taps, `preventDefault` keeps the drag
  from panning. A drag with nothing listening pans at once, without the
  wait. A second finger ends the drag; after a prevented drag the pointers
  go down with the drag action `none` and without pinching until every
  pointer is up. A held Shift or Ctrl makes the drag draw a box or rotate,
  so it doesn't wait for `onDragStart`.
- **Annotation layers drag their features themselves with `draggable: true`
  (#151), and the app saves the drop in `onDragEnd`.** The user chose this
  over #151's first plan, where the app moved the feature with `setState` on
  every `onDrag`: that rebuilt the page and re-sent the whole layer's
  source per step, 36 ms with 1,000 and 140 ms with 10,000 points on Linux
  against about 30 ms with one, and it beat a map-level list of draggable
  layers, which loses the feature's index in its layer's list. On a drag
  start `MapLibreMapState` queries the draggable layers in a 24 px square,
  prefers the nearest point and prevents the pan. `AnnotationManager.startDrag`
  then copies the feature into a one-feature overlay source and layer
  (`maplibre-drag-*`, the layer's own style) above its layer and hides it
  there with a filter on its `maplibre:index` property, which every feature
  of a draggable layer's source gets; app ids stay untouched. Each step
  writes only the overlay, coalesced to the latest geometry while a write
  is in flight, so a step costs about 20 ms at any layer size (the frame).
  Geometries move by the pointer's screen delta per vertex (Point,
  LineString, Polygon). The layer stays controlled: after the drop, the
  overlay stays until the app's list has the new place and its source has
  re-tiled (250 ms after the write, so the old place doesn't flash), or goes
  away after the next frame if the app didn't save it, and the feature snaps
  back. `LayerFeatureEvent` is not generic, because `Layer<Feature<Point>>`
  sits in a `List<Layer>`, where reading a callback field typed by `G` fails
  its covariance check. Callbacks are left out of `Layer.==`; the
  constructor asserts that they come with `draggable`.
- **Annotation layers report taps and hovers on their features with
  `onClick`, `onEnter` and `onLeave` (#647), on the same
  `LayerFeatureEvent` as drags.** #645 named it `LayerDragEvent`; it was
  renamed before a release, so that one event serves every layer callback.
  A layer with any of these callbacks or `draggable` is `interactive`, which
  is part of `Layer.==` and gives its source the `maplibre:index` property.
  A tap queries the clickable layers at the point, and in the 24 px grab
  square if that finds nothing; the topmost layer and its nearest point win.
  Hover, drag and click state is keyed by the manager's entry of a layer,
  not its index, so a reordered list neither repeats `onEnter` nor sends
  events to the wrong layer. `LayerFeatureEvent.feature` is the list's
  feature at `index`.
  Hover comes from new map events, `onPointerMove` (Flutter hover events:
  mice and styluses without a pressed button) and `onPointerLeave` (a
  `MouseRegion` that always wraps the detector, so that the child keeps its
  state). Each move queries the hovered layers at the point, coalesced to
  the latest move while a query runs, and enter/leave are tracked per layer
  like gl-js `mouseenter`/`mouseleave`, but per feature.
- **Style layers report taps and hovers with `onClick`, `onEnter` and
  `onLeave` on the `StyleLayer` object (#647), not with a declarative list
  on `MapLibreMap`.** Annotations are the declarative API and style layers
  the imperative one, so the callbacks are fields like the property setters,
  and constructor parameters of the types with vector features (from the
  generator). They end with the object: the map only calls a layer that is
  still `style.layers[id]`. The event is `StyleLayerFeatureEvent` with the
  `RenderedFeature`. Unlike annotation layers, every style layer under a tap
  reports it, as with gl-js `map.on('click', layerId)`. Enter/leave is per
  feature id, or per layer for features without one. The same query serves
  annotation and style layers. A callback set on a style layer doesn't
  rebuild the map, so `StyleLayers.callbacksChanged` notifies when a layer
  gets its first callback or loses its last one (setter, add, remove,
  dispose), and the map rebuilds to wire the detector's `onClick`,
  `onPointerMove` and `onPointerLeave` only while something needs them. One
  frame late is fine: no tap or move can come in between. The repaint
  triggers of the platforms don't help, they render a map frame and don't
  rebuild widgets.
- **The gesture recognizer of mln-rs recognizes the gestures on every
  platform, from the raw pointers.** `MapGestureDetector` in
  `maplibre_native` hands it each pointer that goes down on the map (with
  its kind, its drag action and whether it may pinch or start a double-tap
  drag), its moves, its release or cancel, and the held Shift and Ctrl keys
  as modes. Scroll wheel steps and keys are discrete deltas, a trackpad's
  pan and pinch continuous deltas with a delta end. The recognizer moves the
  camera with the core's projection-aware math, glides after a release and
  snaps the bearing to north, and reports taps, double taps, long presses,
  pending drags and the box of a box zoom, which the detector draws. The
  user wanted mln-rs functionality wherever it exists, the same gestures on
  every platform, and annotation dragging through the recognizer, which its
  deferred drag decisions (mln-rs #1309) made possible. The shared map
  state in `maplibre_platform_interface` only hands the platform a
  `MapGestureHandlers` (`MapLibreMapState.gestureDetector`, null on a
  platform without one, so that one member says whether the map reports
  clicks): the gesture options and the event callbacks it needs, null
  while nothing listens, so it needs no recognizer of its own.
- **The recognizer takes part in Flutter's gesture arena.** A member of the
  arena (`_MapPointerRecognizer`) forwards the pointers and claims them once
  the recognizer reports `pointerGestureActive`, a long press, or a drag that
  reports its events, also when that drag holds the camera, so that the
  feature drag of an annotation layer stays with the map. The
  recognizer's slop (`GestureMetrics.touchSlop`, 8 px, and `mouseSlop`,
  3 px) is below Flutter's 18 px (`kTouchSlop`), so the map takes every
  drag that starts on it while it can pan, as in GL JS; a scroll view
  around the map only wins the drags that the map can't do, or every drag
  with a `touchSlop` above 18 px. A pointer that the arena gives to another
  member goes to the recognizer as a cancel. The release of a pointer
  whose arena is still open waits for the arena's sweep and goes to the
  recognizer only if the map wins, because the pointer router hands the
  release to the members before the sweep: otherwise a tap on a widget
  that shares its pointers with the map (a `WidgetLayer` cluster) would
  also be a tap of the map. A map alone in its arena wins it right after
  the pointer goes down, so its taps don't wait. Scroll wheels and trackpad
  scale signals go through `pointerSignalResolver`, so a scroll view
  around the map doesn't scroll with them.
  Flutter hit-tests every pointer, so widgets over the map keep theirs.
- **`MapGestureDetector` ticks the recognizer and tracks the camera move
  of its gestures (`_NativeGestures` of `map_state.dart`).** It ticks on the
  next frame or at the time a result asks for, which also times long
  presses and single taps. A gesture's move starts when the result reports
  `pointerGestureActive`, or with a trackpad's first continuous delta, and
  ends once no gesture, glide or ease runs: with the first camera change
  whose event reports neither `gestureInProgress` (which lasts through the
  glide and snap) nor a transition, or with the camera motion event that
  reports both over, which also comes when a gesture ends without moving
  the camera. Both come with the event, not from the map's snapshot, which
  can be newer than the event. A camera change that isn't
  part of the gesture (a discrete step, `moveCamera`, `animateCamera`) ends
  the glide's move at once, and `moveCamera` and `animateCamera` cancel the
  eases of discrete deltas (`GestureInput.deltaCancel`).
- **On web, Flutter is the only hit-tester.** The map's canvas has
  `pointer-events: none`, so the browser hands every pointer to Flutter, and
  widgets over the map don't leak taps and drags to it. Clicks, double, secondary and long clicks
  come from `MapGestureDetector`. The `HtmlElementView` hit-tests as
  transparent: an opaque platform view joins the gesture arena first and
  wins every pointer the arena sweeps, so single and secondary taps (in real
  browsers too) never reached the tap recognizer. A right click, or a Ctrl +
  click on macOS, that starts on the map suppresses the browser's context
  menu once. Only macOS opens the menu on a Ctrl + click; elsewhere the
  flag would wait for the next menu of the page.
- **Widgets over the map need no `PointerInterceptor`.** It only puts an
  invisible HTML element under its child, so that the browser doesn't route
  the pointer to the map's element; the map's element takes no pointers. Non-interactive
  `WidgetLayer` markers still use `TranslucentPointer`, so drags that start
  on them pan the map on every platform.
- **A click waits out the double tap interval only while a double tap
  means something:** the recognizer's `singleTap` is the click while
  `onDoubleClick` is set or the double tap zooms, otherwise its `tap` is,
  at once. A tap of the secondary mouse button is `onSecondaryClick`; as
  in browsers, which fire `dblclick` only for the primary button, a pair
  with a secondary tap is no double tap, and its primary tap gets its click.
- **`MapEventDoubleClick.preventDefault()` stops the double tap zoom**, as
  in gl-js, rather than a `bool` return: a `bool?` callback rejects
  `(e) => setState(...)` and warns on block bodies without a return.
  `onDoubleClick` returns `FutureOr<void>` so it can query features first.
  The recognizer only reports double taps, and the detector zooms in by
  one level around the tap, as a discrete delta, once the callback is done
  and didn't prevent it. A double tap and drag zooms without asking.
- **The gestures follow the recognizer's conventions**, its defaults: a
  right-button or Ctrl + left-button drag turns the map 0.5° per pixel to
  the right and tilts it 0.5° per pixel up, two fingers turn, zoom and tilt
  it, a double tap and drag zooms (down zooms in), and a two-finger tap
  zooms out. A scroll wheel zooms 1/450 level per CSS pixel, as GL JS
  (Flutter web divides the browser's wheel delta by the device pixel ratio
  except on macOS, so the detector multiplies it back); a trackpad pinch
  that arrives as a scale signal zooms by its scale. Shift + left-button
  drag draws a box and zooms into it on release (Escape cancels its
  pointer; a box takes the focus for Escape even without `keyboard`), and the keys move a map that a mouse click focused, as in GL
  JS: arrows pan 100 px, `+` and `-` zoom one level (two with Shift), Shift
  + left and right rotate 15° and Shift + up and down tilt 10°. A touch
  doesn't focus the map, so it doesn't close the on-screen keyboard. A turn
  slows down within 12° of north (the default `MapOptions.detents`), and a
  drag or fling past `maxBounds` or the edge of the world rubber-bands up
  to 120 px and springs back on release; camera calls keep to the limits.
- **A pinch rotates only after its fingers travel
  `PinchGesture.rotateThreshold` logical pixels (default 25) along their
  circle**, the recognizer's `pinchRotateThreshold`, as GL JS; zoom and pan
  are never held back.
- **A long click is the recognizer's long press**, a hold of one pointer
  that a second pointer or a move past the slop ends. The detector gives
  its semantics the long press action itself, as the default semantics
  only find Flutter's own recognizers.
- **`MapGestures.metrics` is a `GestureMetrics` with the slops and times
  of the recognizer's `GestureMetrics` that belong to no one gesture
  (`touchSlop`, `mouseSlop`, `doubleTapSlop`, `doubleTapInterval`,
  `longPressDuration`), with the mln-rs defaults, which a unit test
  compares with `gestureResolveOptions()`.** The thresholds of one gesture
  sit on its options class beside `PinchGesture.rotateThreshold`:
  `PinchGesture.zoomThreshold` and `TwoFingerDragGesture.slop` (the
  recognizer's `pinchPitchSlop`), so they can't be set for a gesture that is
  off. `mouseSlop` is the recognizer's `pointerSlop`, renamed because every
  input is a pointer in Flutter; it is GL JS's `clickTolerance`, also 3 px.
  Times are `Duration`s, as `BoxZoomGesture.duration`.
- **The gesture mode is the subclass of the sealed `MapGestures`:
  `MapGestures()` and `MapGestures.none()` create `DirectGestures`, which
  take every pointer, and `MapGestures.cooperative()` creates
  `CooperativeGestures`.** The user chose a constructor over a
  `cooperative` field (2026-12-20), because the cooperative mode changes
  many gestures and takes parameters of its own: its constructor lists only
  what works in it (`mouseDrag` instead of the touch and mouse `drag`, a
  `scrollWheel` that needs Ctrl or Cmd, the hint options), so no option can
  be set that the mode ignores. The gestures both modes share and `metrics`
  sit on the base class; the detector and `toMln` switch on the subclass,
  and `MapGestures.mouseDrag` is the drag that pans in either mode.
  `restrictedBy` keeps the mode and options of the map's own gestures, and
  a map child's gestures only turn gestures off, whatever their mode. There is
  no cooperative `none()` yet.
- **`MapGestures.cooperative()` (`CooperativeGestures`) leaves a lone
  touch drag and a plain scroll wheel to the page, as GL JS's
  `cooperativeGestures` (#653).** mln-rs has no cooperative mode; the
  detector holds the map back where it competes in the arena. A touch that
  goes down while no other pointer is down gets the drag action `none` (or
  `defer` while drags report events) but keeps `allowPinch` and
  `allowTapDrag`, so it never reports `pointerGestureActive` alone, the map
  never claims it, and a scroll view around the map wins it at 18 px; a
  second finger down before that pinches and claims both. A deferred drag
  of a lone touch doesn't claim at `GestureEventDragPending`: only a drag
  that `onDragStart` prevents (a feature drag) claims and holds the camera;
  one that would pan is decided `none` without holding later pointers, so
  that a second finger still pinches. An asynchronous `onDragStart` races
  the scroll view's slop, so a feature drag in a scroll view may lose to the
  page if the finger moves 18 px before the feature query answers. A wheel
  without Ctrl or Cmd doesn't register with `pointerSignalResolver`, so the
  scroll view scrolls; Ctrl + wheel on web arrives as a scale signal and
  zooms. A trackpad's pinch zooms; its pan and twist are dropped without
  Ctrl or Cmd, and with Ctrl or Cmd its vertical pan zooms by
  `ScrollWheelGesture.zoomPerPixel` and it doesn't pan, because GL JS gets
  a macOS trackpad scroll as wheel events and the hint promises that Cmd +
  scroll zooms. Mouse drags (`mouseDrag`), taps and keys are unchanged, as
  in GL JS. The hint is a plain widget (no Material): white text on a dark
  veil, with English texts that the app replaces (`CooperativeGestures.textOf` keeps
  the defaults), or a `hintBuilder`. **The `hintBuilder` is not part of
  `CooperativeGestures.==`**, because a closure written in `build` is new on
  each rebuild and would count as an options change that calls the native
  `setOptions` again; the detector reads the builder it has on each build.
  It stays in the options rather than on `MapLibreMap`, next to the texts
  it replaces, so that the whole cooperative mode is one constructor.
  `GestureMetrics` can't assert its `Duration`s in its const constructor,
  so `toMln` asserts a positive `longPressDuration` and a
  `doubleTapInterval` that isn't negative, which mln-rs otherwise rejects
  with the whole options, and clamps them in release builds. The hint
  shows once a lone touch drags past `touchSlop` without the recognizer
  driving the camera (or once a deferred drag is decided to pass) and with
  each blocked wheel step, fades out `hintDuration` after the last one,
  and hides when a second finger goes down.
- **A mouse over a map that a drag pans shows `SystemMouseCursors.grab`,
  and `grabbing` while its primary button is down without Shift or Ctrl,
  as GL JS (#601).** The cursor is on the `MouseRegion` inside the
  detector's outer opaque `Listener`, so widgets on the map with a cursor of
  their own win, as Flutter takes the innermost cursor that isn't `defer`.
  A map that can't pan keeps `MouseCursor.defer`. A mouse drag that
  reports its events (`GestureEventDragPending`), such as the feature drag
  of a draggable annotation, shows `grabbing` also while panning is off,
  since the user drags something. A secondary drag, which turns the map,
  keeps `grab`.
- **mln-rs has no roll gesture, so the map has none (#653).** The camera's
  roll is set through camera calls only.
