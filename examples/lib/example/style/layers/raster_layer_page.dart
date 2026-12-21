import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Satellite imagery from raster tiles over a vector map.
@immutable
class RasterLayerPage extends StatefulWidget {
  const RasterLayerPage({super.key});

  @override
  State<RasterLayerPage> createState() => _RasterLayerPageState();
}

class _RasterLayerPageState extends State<RasterLayerPage> {
  RasterStyleLayer? _layer;
  var _opacity = 1.0;
  var _saturation = 0.0;
  var _contrast = 0.0;
  var _hueRotate = 0.0;
  var _brightness = const RangeValues(0, 1);
  RasterResampling _resampling = .linear;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A raster layer draws the image tiles of a raster source, here '
        'satellite imagery below the labels of the style. The options are '
        'its paint properties: the brightness range maps black and white to '
        'other levels. Zoom in past the last zoom level of the imagery to see '
        'the resampling.',
      ),
      options: [
        OptionSlider(
          label: 'Opacity',
          value: _opacity,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _opacity = value);
            _layer?.opacity = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Saturation',
          value: _saturation,
          min: -1,
          max: 1,
          onChanged: (value) {
            setState(() => _saturation = value);
            _layer?.saturation = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Contrast',
          value: _contrast,
          min: -1,
          max: 1,
          onChanged: (value) {
            setState(() => _contrast = value);
            _layer?.contrast = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Hue rotation',
          value: _hueRotate,
          min: 0,
          max: 360,
          format: (value) => '${value.round()}°',
          onChanged: (value) {
            setState(() => _hueRotate = value);
            _layer?.hueRotate = .literal(value);
          },
        ),
        OptionRangeSlider(
          label: 'Brightness',
          values: _brightness,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _brightness = value);
            _layer
              ?..brightnessMin = .literal(value.start)
              ..brightnessMax = .literal(value.end);
          },
        ),
        OptionChoice<RasterResampling>(
          label: 'Resampling',
          values: const {
            RasterResampling.linear: 'Linear',
            RasterResampling.nearest: 'Nearest',
          },
          selected: _resampling,
          onChanged: (value) {
            setState(() => _resampling = value);
            _layer?.resampling = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            // The caldera of Santorini, from Fira to the volcano.
            center: Geographic(lon: 25.415, lat: 36.415),
            zoom: 12.6,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.imagery('satellite'));
    final layer = RasterStyleLayer(
      id: 'satellite',
      sourceId: 'satellite',
      opacity: .literal(_opacity),
      saturation: .literal(_saturation),
      contrast: .literal(_contrast),
      hueRotate: .literal(_hueRotate),
      brightnessMin: .literal(_brightness.start),
      brightnessMax: .literal(_brightness.end),
      resampling: .literal(_resampling),
    );
    // Below the first label layer of the style, so that labels stay on top.
    final firstLabel = style.layers.whereType<SymbolStyleLayer>().firstOrNull;
    await style.layers.add(layer, belowLayerId: firstLabel?.id);
    _layer = layer;
  }
}
