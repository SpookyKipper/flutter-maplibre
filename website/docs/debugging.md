---
icon: lucide/bug
description: 'The map log in Dart, for app logs and bug reports.'
---

# Debugging

## The map log

`MapLibreLog.onMessage` receives the messages that the maps and the
[`OfflineManager`](offline.md) log, such as failed tile requests or style
warnings, so an app can pass them to its own logging:

```dart
MapLibreLog.onMessage = (message) {
  if (message.severity != MapLogSeverity.info) {
    log(message.message, name: 'maplibre.${message.category.name}');
  }
};
```

Each `MapLogMessage` has a `severity`, a `category` such as `httpRequest` or
`parseStyle`, the text and, for some categories, a `code` such as the HTTP
status. The messages still go to the platform's log too. The setting is
static, as the log belongs to the whole app process. Errors also reach
[`onError`](events.md).

## Debug overlays

The `maplibre_debug` package draws what the map does under the
hood as style layers: `CollisionBoxesStyleLayer` shows the boxes that label
placement tested, blue where a label placed and red where it collided, and
`TileBoundariesStyleLayer` shows the edges and ids of the tiles that a
source renders. It is an engine [plugin](plugins.md), built from Rust
source when the app builds:

```dart
void main() {
  MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
  runApp(const MyApp());
}

// In onStyleLoaded:
if (const DebugOverlaysPlugin().isAvailable) {
  style.layers.add(CollisionBoxesStyleLayer(id: 'collision-boxes'));
  style.layers.add(
    TileBoundariesStyleLayer(id: 'tile-boundaries', sourceId: 'openmaptiles'),
  );
}
```

`tileDebugColor()` gives every tile a color of its own, for example as the
color of a fill layer, to see which tile drew a feature. The package is not
published yet, and needs a `maplibre` version newer than the one on pub.dev.
