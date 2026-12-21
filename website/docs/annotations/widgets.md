---
title: 'Widget'
description: 'Show Flutter widgets on the map at geographic positions.'
icon: lucide/layout-grid
---

# Widget Annotations

The `WidgetLayer` jumps a bit out of the row when compared to the other
annotation layers.

<iframe class="ml-demo" src="../../../demo/#/widgets/widget-layer?embedded=true" title="The widget layer example of the demo" loading="lazy" allow="fullscreen"></iframe>

## Differences to other Layers

- The `WidgetLayer` is the only built-in map layer that has support for all kind
  of flutter widgets.
- As the `WidgetLayer` is just a Widget itself, it needs to be placed in
  the `children` list. All the map layers need to be placed in the `layers`
  list.
- `WidgetLayer`s will always be displayed above other layers as it is not part
  of the map style but displayed above.

## Basic Usage

```dart linenums="1" hl_lines="14-32"
@override
Widget build(BuildContext context) {
  return Scaffold(
    appBar: AppBar(title: const Text('Widget Layer')),
    body: MapLibreMap(
      options: MapOptions(
        initCamera: CameraUpdate.position(
          center: Geographic(lon: 0, lat: 0),
          zoom: 3,
        ),
      ),
      children: [
        WidgetLayer(
          markers: [
            Marker(
              // must be the same dimension as the inner widget
              size: const Size.square(50),
              // the longitude / latitude position on the map
              point: Geographic(lon: -10, lat: 0),
              // child can be any flutter widget tree
              child: const Icon(
                Icons.location_on,
                color: Colors.red,
                // must be the same as Marker.size
                size: 50,
              ),
              // the used Icon should be attached to the map at the bottom center 
              alignment: Alignment.bottomCenter,
            ),
          ],
        ),
        // display the UI widgets above the widget markers.
        const SourceAttribution(),
      ],
    ),
  );
}
```

By default, widgets in the `WidgetLayer` stay upright on the screen when the
map gets rotated, pitched or rolled. With `rotate`, a widget's top points
north. With `flat`, a widget lies on the ground: it tilts with the pitch and
curves away with a globe.

Only the widgets that show are built: a widget on the far side of a globe,
or one whose `size` lies wholly outside of the map, leaves the widget tree
and loses its state until it shows again. Set `size` to the size of the
widget, so that the layer keeps every widget that is partly on the map.

## Clusters

With `cluster`, the `WidgetLayer` shows widgets that are close together on
the screen as one widget, built by `builder` for a `MarkerCluster` with its
`markers`, `count`, center `point` and `bounds`. The layer groups them again
whenever the camera moves. A tap on a cluster moves the camera to show its
markers, or calls `onClick` instead; a drag that starts on it pans the map.

```dart
WidgetLayer(
  markers: markers,
  cluster: WidgetLayerCluster(
    radius: 60, // logical pixels between the markers
    maxZoom: 14, // every marker shows on its own from here on
    size: const Size.square(40), // the size of the cluster widget
    builder: (context, cluster) => CircleAvatar(
      child: Text('${cluster.count}'),
    ),
  ),
)
```

Without a `builder`, a cluster is a blue circle with the number of its
markers. A marker in a cluster leaves the widget tree, like a marker
outside of the map. For many markers that don't need to be widgets, a
[clustered `MarkerLayer`](index.md#clusters) draws them with the map's
style layers instead.

## Popups

A popup, such as a card with the name of a place the user tapped, is a
marker of a `WidgetLayer` that takes pointers. Open it in the tap callback
of a layer, and close it in `MapLibreMap.onClick`:

```dart linenums="1"
int? _selected;

@override
Widget build(BuildContext context) {
  return MapLibreMap(
    // A tap on the map closes the popup.
    onClick: (_) => setState(() => _selected = null),
    layers: [
      MarkerLayer(
        points: [for (final place in places) Feature(geometry: Point(place))],
        iconAnchor: const .literal(IconAnchor.bottom),
        onClick: (event) => setState(() => _selected = event.index),
      ),
    ],
    children: [
      WidgetLayer(
        // The popup takes taps, so its buttons work.
        allowInteraction: true,
        markers: [
          if (_selected case final selected?)
            Marker(
              point: places[selected],
              size: const Size(240, 160),
              alignment: Alignment.bottomCenter,
              child: Padding(
                // Room for the marker icon below the popup.
                padding: const EdgeInsets.only(bottom: 48),
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('Hello'),
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
```

`MapLibreMap.onClick` comes before the tap callback of a layer, so a tap on
another marker closes the open popup and then opens the popup of that
marker. A tap on the popup itself never reaches the map. `Align` lets the
popup size itself within the marker's `size`, and taps on the rest of that
box pass through to the map. A widget with a decoration, such as the
`Container` above, takes the taps on its whole box, also on its padding.
Like every marker, the popup hides while its location lies on the far side
of a globe.

<iframe class="ml-demo" src="../../../demo/#/widgets/popups?embedded=true" title="The popups example of the demo" loading="lazy" allow="fullscreen"></iframe>

## Update

To add, remove or alter annotation layers, just use `setState()` like you'd do
with Flutter widgets.

## Animate a marker

A marker that gets a new `point` moves there and keeps its state. To move it
smoothly, rebuild the `WidgetLayer` on each frame of an animation with a
position between the old and the new one. Wrap only the layer in an
`AnimatedBuilder`, so that the map doesn't rebuild:

```dart linenums="1"
import 'package:geobase/geobase.dart' show SphericalGreatCircleExtension;

AnimatedBuilder(
  animation: _animation, // an AnimationController
  builder: (context, _) => WidgetLayer(
    markers: [
      Marker(
        point: _from.spherical.intermediatePointTo(
          _to,
          fraction: _animation.value,
        ),
        size: const Size.square(36),
        child: const Icon(Icons.navigation, size: 36),
      ),
    ],
  ),
),
```

Start the animation with `_animation.forward(from: 0)` when a new position
arrives. The [geobase](https://pub.dev/packages/geobase) package, which
provides `Geographic`, interpolates along the great circle between two
positions, which takes the short way, also across the antimeridian. It also
calculates bearings and destinations. The
[animated markers example](https://github.com/maplibre/flutter-maplibre/blob/main/examples/lib/example/widgets/animated_markers_page.dart)
moves several markers to positions from a simulated live feed this way.

The other annotation layers animate the same way: rebuild them with the
features at their new positions.

Check out
the [example app](https://github.com/maplibre/flutter-maplibre/blob/main/examples/lib/example/widgets/widget_layer_page.dart)
if you want to see how things come together.
