import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Elevation colored by height, from elevation tiles.
@immutable
class ColorReliefLayerPage extends StatefulWidget {
  const ColorReliefLayerPage({super.key});

  @override
  State<ColorReliefLayerPage> createState() => _ColorReliefLayerPageState();
}

class _ColorReliefLayerPageState extends State<ColorReliefLayerPage> {
  ColorReliefStyleLayer? _layer;
  var _opacity = 0.7;
  _Palette _palette = .atlas;
  ColorReliefResampling _resampling = .linear;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A color relief layer colors each pixel by the elevation of a '
        'raster-dem source, with an interpolate expression of elevation(): '
        'a step expression draws bands of height instead of a smooth ramp. '
        'Zoom in to see the resampling.',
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
        OptionChoice<_Palette>(
          label: 'Colors',
          values: {
            for (final palette in _Palette.values) palette: palette.label,
          },
          selected: _palette,
          onChanged: (value) {
            setState(() => _palette = value);
            _layer?.color = value.expression;
          },
        ),
        OptionChoice<ColorReliefResampling>(
          label: 'Resampling',
          values: const {
            ColorReliefResampling.linear: 'Linear',
            ColorReliefResampling.nearest: 'Nearest',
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
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            // The Pyrenees.
            center: Geographic(lon: 0.7, lat: 42.65),
            zoom: 8,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution(), MapScalebar()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain('dem'));
    final layer = ColorReliefStyleLayer(
      id: 'relief',
      sourceId: 'dem',
      opacity: .literal(_opacity),
      color: _palette.expression,
      resampling: .literal(_resampling),
    );
    await style.layers.add(layer, belowLayerId: 'waterway');
    _layer = layer;
  }
}

enum _Palette {
  atlas('Atlas'),
  bands('Bands of 500 m'),
  gray('Gray');

  const _Palette(this.label);

  final String label;

  Expression<Color> get expression => switch (this) {
    atlas => .interpolate(const .linear(), .elevation(), {
      0: const .literal(Color(0xFF2E7D32)),
      500: const .literal(Color(0xFF9CCC65)),
      1000: const .literal(Color(0xFFFFF176)),
      1800: const .literal(Color(0xFFE0A050)),
      2600: const .literal(Color(0xFF8D6E63)),
      3500: const .literal(Color(0xFFECEFF1)),
    }),
    bands => .step(.elevation(), const .literal(Color(0x00000000)), {
      1: const .literal(Color(0xFF1B5E20)),
      500: const .literal(Color(0xFF66BB6A)),
      1000: const .literal(Color(0xFFD4E157)),
      1500: const .literal(Color(0xFFFFB74D)),
      2000: const .literal(Color(0xFFA1887F)),
      2500: const .literal(Color(0xFFFFFFFF)),
    }),
    gray => .interpolate(const .linear(), .elevation(), {
      0: const .literal(Color(0xFF111725)),
      3700: const .literal(Color(0xFFFFFFFF)),
    }),
  };
}
