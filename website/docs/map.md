---
title: 'Map & Camera'
icon: lucide/locate
description: 'Map options, camera updates and animations, gestures, feature queries, paused rendering and maps in the background.'
---

# Map & Camera

## Map options

`MapOptions` configures a `MapLibreMap`. Every option except `initCamera`,
`localIdeographs`, `fallbackFonts`, `systemFonts`, `textLanguage`,
`tiles.cache`, `terrainSkirts` and `terrainDrapeMemoryLimit` can change at
any time, for example with `setState()`, and the map follows:

```dart
MapLibreMap(
  options: MapOptions(
    style: MapStyle.url('https://demotiles.maplibre.org/style.json'),
    initCamera: CameraUpdate.position(
      center: Geographic(lon: 9.17, lat: 47.68),
      zoom: 7,
    ),
    minZoom: 3,
    maxZoom: 18,
    maxPitch: .fixed(85),
    bearingLimit: .free(),
    maxBounds: GeoBox(west: 5, south: 45, east: 17, north: 55),
    movements: MapMovements(pitch: false),
  ),
)
```

| Option                  | Description                                                                     |
|-------------------------|---------------------------------------------------------------------------------|
| `style`                 | The [map style](styles.md). A new style loads when it changes.                  |
| `initCamera`            | Where the map starts, see [below](#initial-camera). Only read once.             |
| `minZoom`, `maxZoom`    | The zoom range the camera stays in.                                             |
| `minPitch`, `maxPitch`  | The pitch range the camera stays in, see [Camera limits](#camera-limits).       |
| `bearingLimit`          | Where the bearing may change, see [Camera limits](#camera-limits).              |
| `maxBounds`             | The area the whole view stays in.                                               |
| `padding`               | The insets of the area the user can see, see [below](#padding-and-focus).       |
| `paddingKeep`           | What stays when the padding changes, see [below](#padding-and-focus).           |
| `northOrientation`      | Where north points at a bearing of 0, such as `.right` on a display mounted on its side. Gestures and the bearing turn with it. |
| `globePanMode`          | How gestures turn a globe, see [below](#globe-panning-and-oblique-views).       |
| `cameraProjection`      | How heights draw, see [below](#globe-panning-and-oblique-views).                |
| `boundsAnimation`       | How the camera moves inside tighter limits, see [Camera limits](#camera-limits). |
| `styleTransitionCurve`  | The curve of the style's transitions, see [Default transition](styles.md#default-transition). |
| `movements`             | What the user may change, see [Gestures](#gestures).                            |
| `gestures`              | Which gestures move the map, see [Gestures](#gestures).                         |
| `tiles`                 | Which tiles the map loads and keeps, see [Tiles and memory](#tiles-and-memory). |
| `maxFrameRate`          | The most frames per second the map renders, see [Frame rate](#frame-rate).      |
| `loadColor`             | The color the map shows until its first frame, such as a dark color in a dark app. |
| `terrainSkirts`         | Whether 3D terrain hides the cracks between its tiles with skirts. Defaults to `true`; turn it off when translucent layers show them. Only read once. |
| `terrainDrapeMemoryLimit` | The most GPU memory in bytes for the layers drawn over 3D terrain; past it, far terrain looks blurrier. No limit by default. Only read once. |
| `localIdeographs` | Draw CJK ideographs, kana and Hangul with local fonts instead of downloading the style's glyphs. Defaults to `true`; `false` draws the style's glyphs. Only read once. |
| `fallbackFonts` | Font files for the text the style's glyphs can't draw, such as Devanagari or Myanmar, see [Fonts](#fonts). Only read once. |
| `systemFonts` | Whether the device's fonts draw what the style's glyphs and `fallbackFonts` don't. Defaults to `true`. Only read once. |
| `textLanguage` | The language whose letter forms the fonts draw labels in, such as Serbian Cyrillic or Traditional Chinese. Defaults to the app's locale. Only read once. |

### Camera limits

By default, the camera looks straight down at the whole world and may tilt
more the closer it comes: the pitch ceiling rises from 0° at zoom 3 to 60°
at zoom 16 (`PitchLimit.standard`). The map stays north up below zoom 5.5
and may turn from there (`BearingLimit.standard`). Camera calls, gestures
and the camera of the style all keep to these limits.

```dart
MapOptions(
  // Up to 85° at every zoom level.
  maxPitch: .fixed(85),
  // Turn at every zoom level.
  bearingLimit: .free(),
)

MapOptions(
  // Up to 30° at zoom 10 and below, 75° from zoom 18.
  maxPitch: .curve(lowZoom: 10, highZoom: 18, lowPitch: 30, highPitch: 75),
  // Always north up.
  bearingLimit: .locked(),
)
```

When the limits get tighter, such as a new `maxBounds` that leaves out the
center, the camera jumps inside them. `MapOptions.boundsAnimation` eases it
there instead:

```dart
MapOptions(
  maxBounds: city,
  boundsAnimation: CameraAnimationEase(duration: Duration(milliseconds: 500)),
)
```

## Initial camera

`initCamera` sets where the map starts. It takes a `CameraUpdate`, like the
camera methods of the controller:

- `CameraUpdate.position` starts at a `center`, `zoom`, `bearing`, `pitch`
  and `roll`.
- `CameraUpdate.bounds`, `CameraUpdate.points` and `CameraUpdate.geometry`
  fit a target into the map from its first frame, inset by `margin`, with an
  optional `focus`, `bearing`, `pitch` and `maxZoom`.
- Without `initCamera`, the map starts at the camera stored in the style.

```dart
MapOptions(
  initCamera: CameraUpdate.bounds(
    GeoBox(west: 9.5, south: 47.4, east: 9.8, north: 47.6),
    padding: EdgeInsets.all(32),
  ),
)
```

## Move the camera

<iframe class="ml-demo" src="../../demo/#/map/camera?embedded=true" title="The camera example of the demo" loading="lazy" allow="fullscreen"></iframe>

Use the `MapController` to move the camera after the map was created. Every
method takes a `CameraUpdate`, and fields of `CameraUpdate.position` that you
leave out keep their value:

```dart
// jump to a position
await controller.moveCamera(
  const CameraUpdate.position(center: Geographic(lon: 9.17, lat: 47.68), zoom: 10),
);

// ease to a position, 300 ms by default
await controller.animateCamera(
  const CameraUpdate.position(zoom: 12, bearing: 45, pitch: 30),
);

// fly to bounds
final result = await controller.animateCamera(
  CameraUpdate.bounds(
    GeoBox(west: 9.5, south: 47.4, east: 9.8, north: 47.6),
    margin: const EdgeInsets.all(32),
  ),
  animation: const CameraAnimation.fly(duration: Duration(seconds: 2)),
);

// the camera that shows some points, without moving the map
final camera = await controller.cameraFor(CameraUpdate.points(stops));

// look at a mountain top from a plane, altitudes in meters
await controller.animateCamera(
  const CameraUpdate.lookAt(
    Geographic(lon: 10.98, lat: 47.42, elev: 2962),
    from: Geographic(lon: 11.1, lat: 47.3, elev: 13000),
  ),
);
```

Besides `center`, `zoom`, `bearing`, `pitch` and `roll`, a camera has a
`fieldOfView`, the vertical angle it sees in degrees, and a
`centerAltitude`, the height of its center above sea level.
`CameraUpdate.lookAt` places the camera at a position in the air, looking
at a target: the map centers on the target and picks the zoom, bearing and
pitch for it. The camera keeps to [`MapOptions.maxPitch`](#camera-limits),
so raise it for views close to the horizon. Over the
[3D terrain](styles.md#3d-terrain), the center stands on the ground; set
`MapOptions.centerClampedToGround` to false to look at a point above it,
such as a peak.

### Padding and focus

`MapOptions.padding` insets the area of the map that the user can see, for
example clear of a bottom sheet or the keyboard. The camera's `center`
draws at its `focus` in that area, the middle by default, and fits fit into
it. A change of the padding applies at once, like a new size of the map.
The `focus` is an `Alignment` that animates like the bearing, so a
navigation app can keep its location low on the screen:

```dart
MapLibreMap(
  options: MapOptions(padding: EdgeInsets.only(bottom: sheetHeight)),
)

await controller.animateCamera(
  CameraUpdate.position(center: location, focus: const Alignment(0, 0.5)),
);
```

When the padding changes, the camera's center moves with the visible area.
With `paddingKeep: PaddingKeep.picture`, the map keeps its picture
instead: the place under the new focus becomes the center, as when a panel
slides over a place the user looks at.

The `margin` of a fit keeps space around its target without moving the
focus; set the fit's `focus` to fit the target into a frame off the middle.
A fit with a `center` keeps that center and fits the target around it, as a
navigation camera keeps the user's location in place with the route ahead
in view:

```dart
await controller.animateCamera(
  CameraUpdate.bounds(route.bounds, center: location, focus: Alignment(0, 0.5)),
);
```

### Globe panning and oblique views

On a globe, `GlobePanMode.turntable`, the default, keeps the bearing while
the globe turns, and stops at the poles. `GlobePanMode.trackball` turns the
globe freely across the poles where `bearingLimit` lets the bearing turn,
so pair it with `bearingLimit: .free()` to turn it at every zoom.

`CameraProjection.oblique` draws heights, such as extruded buildings, as a
fixed shift on the screen instead of in perspective. The ground keeps the
camera's pitch, so with a pitch of 0 the map is an axonometric view:

```dart
MapOptions(
  maxPitch: .fixed(0),
  cameraProjection: .oblique(heightOffset: Offset(0.5, -0.5)),
)
```

### Animations

`CameraAnimation.ease` interpolates the camera over a `duration` along a
`curve`. `CameraAnimation.fly` zooms out and in again like a flight, which
suits far targets; without a `duration`, it takes as long as its `speed`
needs. A flight that would take longer than its `maxDuration`, such as one
across the world, jumps instead:

```dart
controller.animateCamera(
  .position(center: result.location, zoom: 14),
  animation: const .fly(maxDuration: Duration(seconds: 3)),
);
```

`animateCamera` completes when the animation ends, with
`CameraAnimationResult.completed`, or with `CameraAnimationResult.cancelled`
if a gesture, `moveCamera` or `stopCamera()` stopped it. A later
`animateCamera` takes over and completes the earlier one.

## Drive the camera from your app

To drive the camera yourself, for example to follow another map or a
gesture layer of your own, create the map with `MapLibreMap.withCamera` and
rebuild it with a new camera. The map applies each new camera while the widget builds, and its
gestures don't move the camera while one is set.

```dart
MapLibreMap.withCamera(
  camera: CameraPosition(
    center: const Geographic(lon: 9.17, lat: 47.68),
    zoom: zoom, // from your own state
    bearing: 0,
    pitch: 0,
  ),
)
```

The map image shows the camera a frame or two later, and `CameraPosition.of(context)` follows the image, so widgets in
`MapLibreMap.children` stay on the map. Rebuild with the default constructor
to hand the camera back to the gestures and `MapController`.

## Read the camera

`MapController.getCamera()` returns the current camera, and the
`MapController.camera` getter returns it too, or null before the map is
ready. `MapLibreMap.onCameraMove` reports every change, and
`MapController.isCameraMoving` tells whether the camera moves right now.
Widgets in `MapLibreMap.children` can read the camera with
`CameraPosition.of(context)` and rebuild when it changes.

The controller also converts between coordinates and screen positions with
`toScreenLocation`, `toLngLat` and their list variants, and between
coordinates and points in the world square of the map's projection with
`toWorldPoints` and `toLngLatsFromWorldPoints`. `isOccluded()` tells
whether the far side of the globe hides a coordinate, for example to hide a
widget that you place yourself. The controller returns the visible area
with `getVisibleBounds()`, a box around it, and `getVisibleRegion()`, the
coordinates at the four corners of the map, which follow a rotated or tilted
map. `visibleBoundsFor()` returns the area that a camera would show without
moving the map, `getMetersPerPixelAtLatitude()` the scale and
`getTerrainElevation()` the height of the [3D terrain](styles.md#3d-terrain).
`isFullyLoaded` tells whether the style and every tile of the view have
loaded, without waiting for `onIdle`.

## Gestures

<iframe class="ml-demo" src="../../demo/#/map/interaction?embedded=true" title="The interaction example of the demo" loading="lazy" allow="fullscreen"></iframe>

Gestures are the same on every platform: the map's gesture recognizer
recognizes them from the raw pointers that Flutter hands the map. Two
options decide what they do, and everything is on by default:

- `movements` takes a `MapMovements`: what the user may change, with any
  gesture: `pan`, `zoom`, `rotate` and `pitch`.
- `gestures` takes a `MapGestures`: which gestures work, each with its own
  options class. `null` turns a gesture off. Each gesture moves the camera
  only along the movements that are on. `MapGestures()` turns every gesture
  on, `MapGestures.none()` every gesture off, and
  `MapGestures.cooperative()` leaves some gestures to the page (see below).

| Field           | Options                | Gesture                                                       | Moves             |
|-----------------|------------------------|---------------------------------------------------------------|-------------------|
| `drag`          | `DragGesture`          | Drag with one finger or the left mouse button                 | pan               |
| `pinch`         | `PinchGesture`         | Move, spread or twist two fingers on the screen or a trackpad | pan, zoom, rotate |
| `scrollWheel`   | `ScrollWheelGesture`   | Scroll wheel                                                  | zoom              |
| `doubleTap`     | `TapZoomGesture`       | Double tap or double click to zoom in one level               | zoom              |
| `doubleTapDrag` | `TapDragGesture`       | Double tap and drag up or down                                | zoom              |
| `twoFingerTap`  | `TapZoomGesture`       | Tap with two fingers at once to zoom out one level            | zoom              |
| `secondaryDrag` | `SecondaryDragGesture` | Drag with the right mouse button or Ctrl + left button        | rotate, pitch     |
| `twoFingerDrag` | `TwoFingerDragGesture` | Drag two fingers side by side up or down                      | pitch             |
| `boxZoom`       | `BoxZoomGesture`       | Shift + drag with the left mouse button; Escape cancels       | pan, zoom         |
| `keyboard`      | `KeyboardGesture`      | Arrow keys, `+` and `-`; with Shift, arrows rotate and tilt   | pan, zoom, rotate, pitch |

The options set how far a gesture moves the camera, such as the zoom levels
of a double tap or the degrees per pixel of a secondary drag, and its
anchor: `GestureAnchor.focalPoint` keeps the point under the fingers in
place, `GestureAnchor.cameraCenter` the center of the map. The defaults are
the ones of mln-rs. The keyboard moves the map once a mouse click on it
gave it the focus.

A pinch rotates the map only once its fingers travel more than
`PinchGesture.rotateThreshold` logical pixels along their circle, 25 by
default, so that zooming and panning with two fingers doesn't turn the map
by accident. Set it to 0 to rotate right away. Likewise it zooms only once
the fingers spread or close by `PinchGesture.zoomThreshold` zoom levels.

`MapGestures.metrics` takes the `GestureMetrics` that tell gestures apart:
how far a finger (`touchSlop`) or a mouse (`mouseSlop`, the click
tolerance) may move before a press is a drag, how far apart and how quickly
two taps are a double tap (`doubleTapSlop`, `doubleTapInterval`), and how
long a press lasts before it is a long click (`longPressDuration`).

```dart
MapOptions(
  gestures: MapGestures(
    // A click may wander 10 pixels, and a long click takes a second.
    metrics: GestureMetrics(
      mouseSlop: 10,
      longPressDuration: Duration(seconds: 1),
    ),
  ),
)
```

A mouse over a map that a drag pans shows the grab cursor, and the grabbing
cursor while its button is down or it drags a feature of an annotation
layer. Widgets in `MapLibreMap.children` keep their own cursors.

After a drag, pinch or turn is released, the camera glides on along each
axis by the `MapOptions.momentum`: friction slows it down like a puck on
ice, a curve glides like an Android scroll view, and `AxisMomentum.none()`
stops that axis with the finger. The defaults are the ones of mln-rs.

```dart
MapOptions(
  // Pans glide twice as long; zoom, bearing and pitch stop with the fingers.
  momentum: CameraMomentum.none(
    pan: .friction(
      stopSpeed: 10,
      minSpeed: 200,
      halfLife: Duration(milliseconds: 280),
    ),
  ),
)

// No glide at all.
MapOptions(momentum: CameraMomentum.none())
```

Three more options shape how gestures feel. Camera calls of the app ignore
all three.

- `elasticity` (`CameraElasticity`): how far a gesture may push the camera
  past `minZoom`, `maxZoom`, the pitch limits, a locked bearing or
  `maxBounds` before it springs back, per axis. A `null` axis stops hard at
  its limit, and `CameraElasticity.none()` turns all of it off.
- `detents` (`CameraDetents`): values that a gesture slows down at and that
  a gesture or glide ending close by snaps to. By default a turn sticks to
  north within 12° and snaps to it within 7°.
- `notches` (`CameraNotches`): values that report `onCameraNotch` when a
  gesture or its glide crosses them, to play haptic or sound feedback. By
  default only north reports. The event says the axis, the value, the
  `kind` that you gave the notch, and whether the glide crossed it.

```dart
MapLibreMap(
  options: MapOptions(
    // Pinches stick to whole zoom levels.
    detents: CameraDetents(
      zoom: AxisDetent(
        spacing: 1,
        width: 0.1,
        strength: 0.5,
        snapTolerance: 0.1,
      ),
    ),
    // A tick at every zoom level, and another one at north.
    notches: CameraNotches(zoom: [AxisNotch(spacing: 1, kind: 1)]),
  ),
  onCameraNotch: (event) => HapticFeedback.selectionClick(),
)
```

```dart
MapOptions(
  // No tilting and no rotating.
  movements: MapMovements(pitch: false, rotate: false),
  // No scroll wheel zoom; pinching still zooms. A double tap zooms in two
  // levels, around the center of the map.
  gestures: MapGestures(
    scrollWheel: null,
    doubleTap: TapZoomGesture(zoomLevels: 2, anchor: .cameraCenter),
  ),
)

// Only pan, by dragging.
MapOptions(
  movements: MapMovements.none(pan: true),
  gestures: MapGestures.none(drag: DragGesture()),
)
```

A map inside a scroll view takes every drag that starts on it while it can
pan; the scroll view only gets the drags that the map can't do, such as all
of them with `MapMovements(pan: false)`. A scroll wheel over the map zooms
the map and doesn't scroll the view.

To keep a map from trapping the scrolling of a page, such as a store
locator in an article, create its gestures with `MapGestures.cooperative()`,
a mode of its own: a one-finger drag,
a plain scroll wheel turn and a plain two-finger trackpad scroll go to the
page, two fingers on a touch screen move the map, a trackpad pinch zooms
it, and the wheel or the trackpad scroll zooms it while Ctrl or Cmd is
held. The mouse pans with `mouseDrag`, and taps and the keyboard work as
before. While the map lets a gesture pass, it shows a hint over itself
that fades out. The constructor takes the gestures that work in this mode,
each on by default, and the hint's texts, English by default, or a
`hintBuilder` for a hint of your own. A drag that
`onDragStart` prevents right away stays with the map. The drag of a
draggable annotation first looks up the feature under the finger, so a
quick one-finger drag of an annotation may scroll the page instead.

```dart
MapOptions(
  gestures: MapGestures.cooperative(
    touchHint: 'Zwei Finger bewegen die Karte',
    scrollWheelHint: 'Strg + Scrollen zoomt die Karte',
  ),
)
```

The movements and gestures only stop the user. To keep the camera within limits for the app
too, use `minZoom`, `maxZoom`, `minPitch`, `maxPitch`, `bearingLimit` and
`maxBounds`.

Widgets in `MapLibreMap.children` receive their own taps and drags before the
map does.

## Query features

`queryRenderedFeatures` returns the features drawn at a screen position
(`QueryGeometry.point`), in a rectangle (`.rect`), along a line (`.line`) or
anywhere in the map (`.viewport`), optionally only from some layers or matching a filter:

```dart
onClick: (event) async {
  final features = await controller.queryRenderedFeatures(
    .point(event.screenPoint),
    layerIds: ['points'],
    filter: .equal(.get('kind'), .literal('cafe')),
  );
  for (final feature in features) {
    print('${feature.layerId}: ${feature.properties}');
  }
},
```

Each `RenderedFeature` holds its `id`, `properties` and geobase `geometry`, and the
`sourceId`, `sourceLayer` and `layerId` it comes from.

`querySourceFeatures` returns the features of a source in the tiles it loaded,
also those that a filter hides or that lie outside the visible part of the
map. A source loads tiles only while a visible layer uses it. For a vector
tile source, name the `sourceLayer`:

```dart
final countries = await controller.querySourceFeatures(
  'openmaptiles',
  sourceLayer: 'boundary',
  filter: .equal(.get('admin_level'), const .literal(2)),
);
```

## Paused rendering

A map stops rendering while `MapLibreMap.paused` is true, and keeps its style,
camera, sources and cached tiles. Changes made while it is paused show once it
resumes.

Maps also pause on their own while they are hidden by an `IndexedStack` or a
`Visibility` that keeps their state, or while `TickerMode` is disabled, as for
a route that another route covers. Set `paused` for the cases Flutter does not
report, such as a kept-alive page of a `PageView` or `TabBarView` while
another page shows:

```dart
MapLibreMap(
  paused: _tabController.index != 0,
  options: MapOptions(/* ... */),
)
```

`MapController.isRenderingPaused` and the `onRenderingChanged` callback tell
whether the map renders.

## Frame rate

A map renders only while something changes, such as the camera or a
source, and about as many frames as the display shows.
`MapOptions.maxFrameRate` lowers that, for example for an app that shows a
map all day and should save battery and heat:

```dart
MapOptions(maxFrameRate: 30)
```

Animations and gestures then move in fewer, larger steps.

## Fonts

The map draws labels with the style's glyphs, which it downloads from the
style's `glyphs` URL. Those can't shape complex scripts such as Devanagari,
Myanmar or Khmer, and leave out characters they don't have. The map draws
such text with local fonts instead: the font files of
`MapOptions.fallbackFonts`, then the device's fonts. On web, the browser
draws what the fallback fonts don't.

```dart
MapOptions(
  fallbackFonts: [
    // A font that the app bundles, listed under `flutter: assets:` in its
    // pubspec.yaml.
    FontFace.asset(
      'assets/fonts/NotoSansDevanagari-Regular.ttf',
      unicodeRange: ['U+0900-097F'],
    ),
    FontFace(url: 'https://example.com/NotoSansMyanmar-Regular.ttf'),
  ],
  // The same labels on every device, for example in screenshot tests.
  systemFonts: false,
)
```

`FontFace(url:)` takes a URL with its scheme, such as `https://`, or
`file://` except on web. `unicodeRange` takes CSS `unicode-range` values,
such as `U+0900-097F`, and defaults to every character of the font. Each
character comes from the first font whose range covers it. If that font
fails to load, for example from a wrong URL or without network, the fonts
after it don't draw the character either, so give a downloaded font a
narrow range or list it after the bundled ones.

With `localIdeographs` (on by default), local fonts also draw CJK
ideographs, kana and Hangul. `systemFonts: false` leaves out the device's
fonts, so labels look the same everywhere but text that no glyph or
fallback font has stays empty.

## Tiles and memory

`MapOptions.tiles` takes a `TileLoading` that trades detail for memory and
data. The defaults are the ones of the map engine.

```dart
MapOptions(
  tiles: TileLoading(
    prefetchZoomDelta: 0, // no coarse tiles while the current ones load
    lodZoomShift: -1, // coarser tiles everywhere
    cache: false, // drop tiles that leave the view
  ),
)
```

| Field               | Description                                                                                       |
|---------------------|---------------------------------------------------------------------------------------------------|
| `prefetchZoomDelta` | How many zoom levels lower the map also loads tiles, to show a coarse map early. Defaults to 4.   |
| `lodZoomTolerance`  | How far a tile's zoom may stray from the one its size calls for, mostly on pitched views. Defaults to 2.5. |
| `lodZoomShift`      | Zoom levels to add when picking tiles: below 0 loads fewer, coarser tiles. Defaults to 0.         |
| `cache`             | Whether tiles that leave the view stay in memory. Defaults to `true`. Only read once.             |

When the system runs low on memory, every map frees the caches that it can
rebuild, such as tiles that left the view.

## In the background

While the app is in the background, every map, paused or not, stops
rendering and frees the textures it draws into, so iOS can freeze the app
instead of terminating it. Not on web. The map keeps its style, sources,
camera, loaded tiles and labels, and feature queries still answer. When the
app comes back, the map shows its tiles and labels at once. A map that is
only `paused` keeps its textures and its last frame.

## Capture the map

`MapController.takeSnapshot()` captures the map as it is shown, encoded as a
PNG image. The capture covers the map itself: the widgets of
`MapLibreMap.children` are drawn over it and are not part of it. Use it to
save the map on its own, and on web also to capture it from Flutter at all,
since the map draws outside the Flutter tree there and a capture of that tree
leaves it out:

```dart
final png = await controller.takeSnapshot();
```

The image is the size of the map in logical pixels multiplied by
`pixelRatio`, rounded up to whole pixels. `pixelRatio` must be greater than
zero and defaults to the device pixel ratio, so the capture has the
resolution of the screen.

The map must have drawn a frame, which it has not right after it was created:
wait for `onRenderFrame` before capturing from `onMapCreated` or
`onStyleLoaded`, or the capture shows an empty map. The capture holds the
frame that the map last showed.

The call returns null while the map has no size, on web until the map is
created, and on every other platform until it has painted.

### Without a map on screen

`MapSnapshotter.takeSnapshot()` renders a style to a PNG image without a
`MapLibreMap`, for example for map thumbnails in a list or a map in a PDF:

```dart
final png = await MapSnapshotter.takeSnapshot(
  style: .url(styleUrl),
  size: const Size(300, 200),
  camera: .bounds(routeBounds, margin: const EdgeInsets.all(16)),
);
```

Each call renders on a map of its own that is never shown, once the style
and every tile, glyph and image of the image have loaded, and releases that
map again. The image is `size` multiplied by `pixelRatio`, which defaults to
the device pixel ratio. `camera` takes the same updates as
`MapOptions.initCamera`, so it can fit bounds, points or a geometry; without
it, the image shows the camera of the style. Requests follow the
[network settings](network.md), and the resources go to the cache that every
map shares.

Labels use the forms of `textLanguage`, by default those of the platform's
locale: unlike a map, the snapshotter has no `BuildContext` to read the
app's `Localizations` locale from, so pass it to follow the app.

The image waits for every resource it needs, at most `timeout` (30 seconds
by default). The call throws a `MapSnapshotException` when the style fails
to load (also for invalid JSON or a missing asset), when the image fails to
render, for example when it is larger than the GPU's textures allow (4096
pixels on some older Android devices), or when it doesn't finish within
`timeout`. Tiles, glyphs and images that fail to load are left out of the
image. To add sources or layers to the image, put them in the style JSON
(`MapStyle.json`).
