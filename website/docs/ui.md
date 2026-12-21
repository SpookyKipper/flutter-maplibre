---
icon: lucide/gamepad-directional
description: 'The compass, scale bar, attribution, control buttons, and how to place them on the map.'
---

# User Interface

To accomplish a unified and easy to use user interface across the different
platforms, the package has some flutter widgets, that are rendered above the
map. These UI elements are just like every other Flutter widgets and can be used
in the `children` List of the `MapLibreMap` widget.

```dart hl_lines="6-9"
@override
Widget build(BuildContext context) {
  return MapLibreMap(
    // ...
    children: <Widget>[
      MapScalebar(),
      SourceAttribution(),
      MapControlButtons(),
      MapCompass(),
    ],
  );
}
```

See the
[map controls page of the example app](https://github.com/maplibre/flutter-maplibre/blob/main/examples/lib/example/map/controls_page.dart)
for a full implementation.

All widgets inside the `children` List are within the `MapLibreMap` context and
have access to the following helpful functions.

- `MapController.maybeOf()`
- `MapController.of()`
- `CameraPosition.maybeOf()`
- `CameraPosition.of()`

See [Map children](children.md) for what else a widget in `children` can do.

## Placing Widgets

Each widget of this page places itself with its `alignment` and `padding`.
To put several of them at the same place without overlapping, wrap them in a
`MapAlign`. It stacks them from top to bottom, or side by side with
`direction: Axis.horizontal`, and the widgets inside leave out their own
`alignment` and `padding`.

```dart
MapLibreMap(
  children: const [
    MapAlign(
      alignment: Alignment.topRight,
      children: [MapCompass(), MapControlButtons()],
    ),
    MapAlign(
      alignment: Alignment.bottomLeft,
      children: [MapScalebar()],
    ),
    SourceAttribution(),
  ],
)
```

`MapAlign` is the group, and the widgets of this page are its items: alone,
an item places itself, inside a `MapAlign` the group places it. Make your
own widgets items with `MapAlignItem`:

```dart
MapAlignItem(
  alignment: Alignment.bottomRight,
  child: MyButton(),
)
```

Inside a `MapAlign`, `MapAlignItem` shows `MyButton` where the group puts
it. Alone, it puts it at the bottom right.

## Source Attribution

Many sources require proper attribution to comply with their licensing or terms
of service. Use the `SourceAttribution` widget that fetches the attached
attributions and displays them on the map.

![Attribution](../assets/images/ui/attribution.jpg)

## Map Compass

The `MapCompass` widget helps the user orientating by indicating north and
gives the user the open to reset the map rotation with a click on the compass.

![Compass](../assets/images/ui/compass.jpg)

## Map Scalebar

The `MapScalebar` widget shows the current scale of the map center for the
current latitude and zoom level.

![Scalebar](../assets/images/ui/scalebar.jpg)

## Map Control Buttons

Zoom buttons are great for accessibility reasons and great for non-tech-savvy
users to navigate the map. You can use the `MapControlButtons` widget to render
the default zoom buttons on the map.

Set `onTrackingPressed` to show an additional location button, and `tracking`
to the tracking of your [UserLocationLayer](user-location.md), which the button
shows. See [User Location](user-location.md#tracking) for an example.

Set `onGlobePressed`, `onTerrainPressed` or `onFullscreenPressed` to show a
toggle for a globe, the terrain or fullscreen, and `globe`, `terrain` or
`fullscreen` to its state; a toggle that is on swaps its colors. The app
keeps the state and changes the map. `terrain` defaults to whether the style
has a terrain.

```dart
StyleController? _style;
bool _globe = false;

MapLibreMap(
  onStyleLoaded: (style) => _style = style,
  children: [
    MapControlButtons(
      globe: _globe,
      onGlobePressed: () {
        setState(() => _globe = !_globe);
        _style?.setProjection(.literal(_globe ? .globe : .mercator));
      },
    ),
  ],
)
```

![Zoom Control Buttons](../assets/images/ui/zoom-buttons.jpg)

<iframe class="ml-demo" src="../../demo/#/map/controls?embedded=true" title="The map controls example of the demo" loading="lazy" allow="fullscreen"></iframe>
