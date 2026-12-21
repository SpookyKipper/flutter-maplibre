import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Earthquakes as a heatmap that turns into circles when zoomed in.
@immutable
class HeatmapLayerPage extends StatefulWidget {
  const HeatmapLayerPage({super.key});

  @override
  State<HeatmapLayerPage> createState() => _HeatmapLayerPageState();
}

class _HeatmapLayerPageState extends State<HeatmapLayerPage> {
  HeatmapStyleLayer? _layer;
  var _radius = 20.0;
  var _intensity = 3.0;
  var _opacity = 1.0;
  var _byMagnitude = true;
  _Ramp _ramp = .brand;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The weight of each earthquake is its magnitude. The heatmap fades '
        'out between zoom 7 and 9, where a circle layer takes over. The color '
        'is an expression of heatmapDensity(), from no earthquakes to many.',
      ),
      options: [
        OptionSlider(
          label: 'Radius at zoom 9',
          value: _radius,
          min: 5,
          max: 50,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _radius = value);
            _layer?.radius = _radiusOf(value);
          },
        ),
        OptionSlider(
          label: 'Intensity at zoom 9',
          value: _intensity,
          min: 0.5,
          max: 6,
          onChanged: (value) {
            setState(() => _intensity = value);
            _layer?.intensity = _intensityOf(value);
          },
        ),
        OptionSlider(
          label: 'Opacity',
          value: _opacity,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _opacity = value);
            _layer?.opacity = _opacityOf(value);
          },
        ),
        OptionSwitch(
          label: 'Weight by magnitude',
          subtitle: 'Otherwise every earthquake counts the same',
          value: _byMagnitude,
          onChanged: (value) {
            setState(() => _byMagnitude = value);
            _layer?.weight = _weightOf(value);
          },
        ),
        OptionChoice<_Ramp>(
          label: 'Colors',
          values: {for (final ramp in _Ramp.values) ramp: ramp.label},
          selected: _ramp,
          onChanged: (value) {
            setState(() => _ramp = value);
            _layer?.color = _colorOf(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 165, lat: 10),
            zoom: 1.8,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(
      const GeoJsonSource.url(id: 'earthquakes', url: ExampleData.earthquakes),
    );
    final layer = HeatmapStyleLayer(
      id: 'earthquakes-heat',
      sourceId: 'earthquakes',
      weight: _weightOf(_byMagnitude),
      // A multiplier on top of the weight.
      intensity: _intensityOf(_intensity),
      color: _colorOf(_ramp),
      radius: _radiusOf(_radius),
      opacity: _opacityOf(_opacity),
    );
    await style.layers.add(layer);
    _layer = layer;
    await style.layers.add(
      CircleStyleLayer(
        id: 'earthquakes-circles',
        sourceId: 'earthquakes',
        minZoom: 7,
        radius: .product([.get('mag').asNumber(), const .literal(3)]),
        color: const .literal(Color(0xFFEF8A62)),
        strokeColor: const .literal(Color(0xFFFFFFFF)),
        strokeWidth: const .literal(1),
        opacity: .interpolate(const .linear(), .zoom(), {
          7: const .literal(0),
          8: const .literal(1),
        }),
      ),
    );
  }

  static Expression<num> _radiusOf(double radius) => .interpolate(
    const .linear(),
    .zoom(),
    {0: const .literal(6), 9: .literal(radius)},
  );

  static Expression<num> _intensityOf(double intensity) => .interpolate(
    const .linear(),
    .zoom(),
    {0: const .literal(1), 9: .literal(intensity)},
  );

  /// Increases the weight with the magnitude, or 1 for every earthquake.
  static Expression<num> _weightOf(bool byMagnitude) => byMagnitude
      ? .interpolate(const .linear(), .get('mag').asNumber(), {
          0: const .literal(0),
          6: const .literal(1),
        })
      : const .literal(0.5);

  /// [opacity], fading out towards the circles.
  static Expression<num> _opacityOf(double opacity) => .interpolate(
    const .linear(),
    .zoom(),
    {7: .literal(opacity), 9: const .literal(0)},
  );

  /// The color ramp, from 0 (low density) to 1 (high density). It starts
  /// transparent for a blur-like effect.
  static Expression<Color> _colorOf(_Ramp ramp) =>
      .interpolate(const .linear(), .heatmapDensity(), {
        for (final (index, color) in ramp.colors.indexed)
          index / (ramp.colors.length - 1): .literal(color),
      });
}

enum _Ramp {
  brand('Blue to red', [
    Color(0x00285DAA),
    Color(0xFF285DAA),
    Color(0xFF95BEFA),
    Color(0xFFFDDBC7),
    Color(0xFFEF8A62),
    Color(0xFFB2182B),
  ]),
  fire('Fire', [
    Color(0x00000000),
    Color(0xFF5C0A0A),
    Color(0xFFB71C1C),
    Color(0xFFF57C00),
    Color(0xFFFFEB3B),
    Color(0xFFFFFFFF),
  ]),
  viridis('Viridis', [
    Color(0x00440154),
    Color(0xFF440154),
    Color(0xFF3B528B),
    Color(0xFF21918C),
    Color(0xFF5EC962),
    Color(0xFFFDE725),
  ]);

  const _Ramp(this.label, this.colors);

  final String label;
  final List<Color> colors;
}
