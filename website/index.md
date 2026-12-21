---
title: Home
description: Interactive vector maps for Flutter on Android, iOS, macOS, Windows, Linux and web, built on MapLibre.
hide: [ navigation, toc ]
---

<div class="ml-hero" markdown>
<div markdown>

# MapLibre Flutter

<p class="ml-hero__tagline">
Interactive vector maps for Android, iOS, macOS, Windows, Linux and web.
Use any MapLibre or Mapbox compatible style from any tile provider or your own
server. `maplibre` needs no API key of its own and has no vendor lock-in.
</p>

<div class="ml-hero__buttons" markdown>
[Get started](docs/getting-started/setup.md){ .md-button .md-button--primary }
[Live demo](demo/){ .md-button }
[GitHub](https://github.com/maplibre/flutter-maplibre){ .md-button }
</div>

<div class="ml-badges" markdown>
[![Pub Version](https://img.shields.io/pub/v/maplibre?include_prereleases)](https://pub.dev/packages/maplibre)
[![likes](https://img.shields.io/pub/likes/maplibre?logo=flutter)](https://pub.dev/packages/maplibre)
[![stars](https://img.shields.io/github/stars/maplibre/flutter-maplibre?style=flat&logo=github)](https://github.com/maplibre/flutter-maplibre)
[![Pub Downloads](https://img.shields.io/pub/dm/maplibre)](https://pub.dev/packages/maplibre)
</div>

</div>
<div class="ml-hero__image">
<iframe src="demo/#/kiosk?embedded=true" title="A tour through the showcases of the live demo" loading="lazy" allow="fullscreen"></iframe>
</div>
</div>

<div class="grid cards" markdown>

-   :lucide-monitor-smartphone:{ .lg .middle } __Six platforms, one API__

    ---

    Android, iOS, macOS, Windows, Linux and web, with the same gestures and
    behavior on each of them.

    [:lucide-arrow-right: Platform setup](docs/getting-started/platforms.md)

-   :lucide-layers:{ .lg .middle } __Made for Flutter__

    ---

    Maps render into a Flutter `Texture` (an HTML element on web). Annotations
    are declarative layers
    that you update with `setState()`, and widgets compose with the map.

    [:lucide-arrow-right: Annotations](docs/annotations/index.md)

-   :lucide-zap:{ .lg .middle } __Fast interop__

    ---

    The package calls MapLibre through FFI instead of platform channels, so
    the camera and the style layers can be read synchronously.

    [:lucide-arrow-right: Architecture](docs/contributing/architecture.md)

-   :lucide-paintbrush:{ .lg .middle } __The full style spec__

    ---

    Typed style layers, sources and expressions for vector and raster tiles,
    PMTiles, MBTiles, hillshading, heatmaps and 3D extrusions.

    [:lucide-arrow-right: Style layers](docs/style-layers/index.md)

-   :lucide-wifi-off:{ .lg .middle } __Offline maps__

    ---

    Download regions or only the tiles along a route, and cache what the map
    loads.

    [:lucide-arrow-right: Offline & Cache](docs/offline.md)

-   :lucide-scale:{ .lg .middle } __Open source__

    ---

    BSD-3-Clause licensed, with no usage fees. Choose a tile provider or host
    your own tiles.

    [:lucide-arrow-right: Compare packages](compare/index.md)

</div>

## Your first map { .ml-section-title }

<div class="ml-split" markdown>
<div markdown>

```dart
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart';

MapLibreMap(
  options: MapOptions(
    style: MapStyle.url(
      'https://tiles.versatiles.org/assets/styles/colorful/style.json',
    ),
    initCamera: .position(
      center: Geographic(lon: 9.17, lat: 47.68),
      zoom: 7,
    ),
  ),
  layers: [
    CircleLayer(
      points: [
        Feature(geometry: Point(Geographic(lon: 9.17, lat: 47.68))),
      ],
      color: const .literal(Colors.blue),
      radius: const .literal(12),
    ),
  ],
  children: const [MapScalebar(), MapCompass()],
)
```

</div>
<div markdown>

![First map](assets/images/first_map.jpg)

</div>
</div>

## What you can build { .ml-section-title }

<p class="ml-section-lead">
Every example runs in the <a href="demo/">live demo</a>, and its code is in the
<a href="https://github.com/maplibre/flutter-maplibre/tree/main/examples/lib">example app</a>.
</p>

<div class="ml-gallery">
  <a href="demo/#/showcase/flights"><img src="assets/images/showcase-flights.jpg" alt="" loading="lazy"><span>Widgets on the globe</span></a>
  <a href="demo/#/showcase/3d-city"><img src="assets/images/showcase-london.jpg" alt="" loading="lazy"><span>3D buildings</span></a>
  <a href="demo/#/showcase/summits"><img src="assets/images/showcase-tilt.jpg" alt="" loading="lazy"><span>Mountains with widgets</span></a>
  <a href="demo/#/style/layers/heatmap"><img src="assets/images/layers/heatmap_layer.jpg" alt="" loading="lazy"><span>Heatmaps</span></a>
  <a href="demo/#/style/layers/hillshade"><img src="assets/images/layers/hillshade_layer.jpg" alt="" loading="lazy"><span>Hillshading</span></a>
  <a href="demo/#/style/layers/raster"><img src="assets/images/layers/raster_layer.jpg" alt="" loading="lazy"><span>Satellite imagery</span></a>
  <a href="demo/#/style/layers/color-relief"><img src="assets/images/layers/color_relief_layer.jpg" alt="" loading="lazy"><span>Color relief</span></a>
  <a href="demo/#/annotations/layers"><img src="assets/images/annotations/annotations.jpg" alt="" loading="lazy"><span>Annotations</span></a>
</div>

## Platforms { .ml-section-title }

- **Android**: OpenGL ES 3.0
- **iOS** and **macOS**: Metal
- **Windows**: Vulkan, shared with Flutter via D3D11
- **Linux**: Vulkan, shared with Flutter via OpenGL
- **Web**: WebGL 2, mln-rs in WebAssembly

See [Features](features/index.md) for what each platform supports.

## Contributing { .ml-section-title }

Contributions of any kind are welcome:

- Star the project on [GitHub](https://github.com/maplibre/flutter-maplibre) and
  like it on [pub.dev](https://pub.dev/packages/maplibre).
- [Share what you built](https://github.com/maplibre/flutter-maplibre/discussions/categories/show-and-tell)
  and give feedback.
- [Report bugs](https://github.com/maplibre/flutter-maplibre/issues/new?labels=bug&template=1-bug.yml)
  or [request features](https://github.com/maplibre/flutter-maplibre/issues/new?labels=feature&template=2-feature.yml).
- Chat with us in `#flutter-maplibre` on the [OpenStreetMap US Slack](https://slack.openstreetmap.us).
- Improve the code or the docs, see [Local development](docs/contributing/development.md).

[![List of contributors](https://contrib.rocks/image?repo=maplibre/flutter-maplibre)](https://github.com/maplibre/flutter-maplibre/graphs/contributors)

<div class="ml-cta" markdown>
[Get started](docs/getting-started/setup.md){ .md-button .md-button--primary }
[Read the docs](docs/index.md){ .md-button }
</div>
