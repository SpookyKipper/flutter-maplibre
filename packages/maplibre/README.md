<div align="center">

<img alt="MapLibre Logo" src="https://maplibre.org/img/maplibre-logos/maplibre-logo-for-light-bg.svg" width="240">

# MapLibre Flutter

[![Pub Version](https://img.shields.io/pub/v/maplibre?include_prereleases)](https://pub.dev/packages/maplibre)
[![stars](https://img.shields.io/github/stars/maplibre/flutter-maplibre?style=flat&logo=github)](https://github.com/maplibre/flutter-maplibre)
[![likes](https://img.shields.io/pub/likes/maplibre?logo=flutter)](https://pub.dev/packages/maplibre)
[![Pub Points](https://img.shields.io/pub/points/maplibre)](https://pub.dev/packages/maplibre/score)
[![Pub Downloads](https://img.shields.io/pub/dm/maplibre)](https://pub.dev/packages/maplibre)
[![codecov](https://codecov.io/gh/maplibre/flutter-maplibre/graph/badge.svg)](https://codecov.io/gh/maplibre/flutter-maplibre)
[![style: very good analysis](https://img.shields.io/badge/style-very_good_analysis-B22C89.svg)](https://pub.dev/packages/very_good_analysis)

Interactive vector maps for Flutter on Android, iOS, macOS, Windows, Linux and
web, built on [MapLibre](https://maplibre.org). Show any MapLibre or Mapbox
compatible style, from any tile provider or your own server. `maplibre` needs
no API key of its own; keys and fees depend only on the tile provider you
choose.

<p align="center">
  <a href="https://maplibre.org/flutter-maplibre/demo">
    <img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/social-preview.jpg" alt="A globe in front of the stars, mountains on 3D terrain and 3D buildings in London" width="100%" />
  </a>
</p>

<p align="center">
  <a href="https://maplibre.org/flutter-maplibre/docs/getting-started/setup/"><b>Get started</b></a> ·
  <a href="https://maplibre.org/flutter-maplibre/demo"><b>Live demo</b></a> ·
  <a href="https://maplibre.org/flutter-maplibre/docs/"><b>Documentation</b></a> ·
  <a href="https://pub.dev/documentation/maplibre/latest/maplibre/"><b>API reference</b></a>
</p>

</div>

## Features

- **Six platforms, one API**: Android, iOS, macOS, Windows, Linux and web,
  with the same gestures and behavior everywhere.
- **Flutter first**: maps render into a Flutter `Texture` (an HTML element on
  web), so widgets over and around the map compose like any other widget. Annotations are declarative
  layers that you update with `setState()`.
- **Fast interop**: calls MapLibre through FFI (and JS interop on web)
  instead of platform channels, and many values, such as the
  camera and the style layers, can be read synchronously.
- **The full style spec**: typed style layers, sources and expressions, vector
  and raster tiles, PMTiles, MBTiles, MapLibre Tiles (MLT), hillshading,
  heatmaps and 3D extrusions.
- **Offline maps**: download regions or the tiles along a route.
- **Batteries included**: user location, compass, scale bar, attribution, zoom
  buttons, clustering, feature queries and events for taps, drags and hover.

## Quick start

```dart
import 'package:maplibre/maplibre.dart';

MapLibreMap(
  options: MapOptions(
    style: MapStyle.url(
      'https://tiles.versatiles.org/assets/styles/colorful/style.json',
    ),
    initCamera: .position(center: Geographic(lon: 9.17, lat: 47.68), zoom: 7),
  ),
  layers: [
    CircleLayer(
      points: [Feature(geometry: Point(Geographic(lon: 9.17, lat: 47.68)))],
      color: const .literal(Colors.blue),
      radius: const .literal(12),
    ),
  ],
)
```

See [Installation](https://maplibre.org/flutter-maplibre/docs/getting-started/setup/)
and [Platform setup](https://maplibre.org/flutter-maplibre/docs/getting-started/platforms/)
for the steps each platform needs.

## Platforms

- **Android**: OpenGL ES 3.0
- **iOS** and **macOS**: Metal
- **Windows**: Vulkan, shared with Flutter via D3D11
- **Linux**: Vulkan, shared with Flutter via OpenGL
- **Web**: WebGL 2, mln-rs in WebAssembly

## 👀 Preview

<table>
  <tbody>
    <tr>
      <td align="center" width="50%">
        <strong>Globe with satellite imagery</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/showcase/globe"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/showcase-globe.jpg" alt="Satellite imagery on a globe in front of the stars" /></a>
      </td>
      <td align="center" width="50%">
        <strong>3D buildings</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/showcase/3d-city"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/showcase-london.jpg" alt="Tower Bridge and the Shard in London as 3D buildings" /></a>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <strong>Widgets on the globe</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/showcase/flights"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/showcase-flights.jpg" alt="Planes as Flutter widgets flying around a globe" /></a>
      </td>
      <td align="center" width="50%">
        <strong>Mountains with widgets</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/showcase/summits"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/showcase-tilt.jpg" alt="Peaks labeled by Flutter widgets on 3D terrain" /></a>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <strong>Fill extrusions</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/fill-extrusion"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/fill_extrusion_layer.jpg" alt="Fill extrusions" /></a>
      </td>
      <td align="center" width="50%">
        <strong>Satellite imagery</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/raster"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/raster_layer.jpg" alt="Satellite imagery" /></a>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <strong>Hillshade</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/hillshade"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/hillshade_layer.jpg" alt="Hillshade" /></a>
      </td>
      <td align="center" width="50%">
        <strong>Color relief</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/color-relief"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/color_relief_layer.jpg" alt="Color relief" /></a>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <strong>Heatmaps</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/heatmap"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/heatmap_layer.jpg" alt="Heatmaps" /></a>
      </td>
      <td align="center" width="50%">
        <strong>Lines from vector tiles</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/line"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/line_layer.jpg" alt="Lines from vector tiles" /></a>
      </td>
    </tr>
    <tr>
      <td align="center" width="50%">
        <strong>Annotations</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/annotations/layers"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/annotations/annotations.jpg" alt="Annotations" /></a>
      </td>
      <td align="center" width="50%">
        <strong>Symbols</strong>
        <a href="https://maplibre.org/flutter-maplibre/demo/#/style/layers/symbol"><img src="https://raw.githubusercontent.com/maplibre/flutter-maplibre/274fde0af6bff1328b2119a50a0b113375774df8/website/assets/images/layers/symbol_layer.jpg" alt="Symbols" /></a>
      </td>
    </tr>
  </tbody>
</table>

## maplibre or maplibre_gl?

There are two Flutter packages for MapLibre. They take different approaches:

|                 | `maplibre` (this package)                                                         | `maplibre_gl`                                                                    |
|-----------------|-----------------------------------------------------------------------------------|----------------------------------------------------------------------------------|
| Principle       | A modern Dart API, made to fit into Flutter                                       | An API modeled on the MapLibre Android and iOS SDKs, with an annotation manager  |
| Core            | [mln-rs](https://github.com/maplibre/mln-rs), with a Rust core, on every platform | MapLibre Native Android and iOS (C++), MapLibre GL JS on web                     |
| Platforms       | Android, iOS, macOS, Windows, Linux, web                                          | Android, iOS, web                                                                |
| Interop         | FFI, JS interop on web                                                            | Platform channels, JS interop on web                                             |
| Map in Flutter  | `Texture`, HTML element on web                                                    | Platform view, HTML element on web                                               |
| API             | Declarative annotations and an imperative controller, synchronous where possible | Imperative controller, asynchronous                                              |

The
[comparison](https://maplibre.org/flutter-maplibre/compare/) covers other map
packages as well.

## ❤️ Development & Contributing

All kinds of contributions are welcome. Thanks a lot if you consider to
contribute in any way! There are different ways how you can help the
development:

- 🌟 Give the project on [GitHub](https://github.com/maplibre/flutter-maplibre) a
  star and like it on [pub.dev](https://pub.dev/packages/maplibre). This helps
  the package to grow!
- 🪴 Use the package in your project
  and [share feedback](https://github.com/maplibre/flutter-maplibre/discussions/categories/show-and-tell).
- 🐛
  Open [bug reports](https://github.com/maplibre/flutter-maplibre/issues/new?assignees=&labels=bug&projects=&template=1-bug.yml)
  in case you find any.
- 💡 If you need a specific
  feature, [open a feature request](https://github.com/maplibre/flutter-maplibre/issues/new?assignees=&labels=feature&projects=&template=2-feature.yml&title=%5BFEATURE%5D+%3Ctitle%3E).
  or [post your idea as discussion](https://github.com/maplibre/flutter-maplibre/discussions/categories/ideas).
- 💬 Use the [invite link](https://slack.openstreetmap.us) to chat with us on Slack in the `#flutter-maplibre` channel.
- 📖 Enhance the package documentation.

## 😎 A huge thanks to all contributors!

[![List of contributors](https://contrib.rocks/image?repo=maplibre/flutter-maplibre)](https://github.com/maplibre/flutter-maplibre/graphs/contributors)