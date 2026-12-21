import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Shaded relief of the Alps from elevation tiles.
@immutable
class HillshadeLayerPage extends StatefulWidget {
  const HillshadeLayerPage({super.key});

  @override
  State<HillshadeLayerPage> createState() => _HillshadeLayerPageState();
}

class _HillshadeLayerPageState extends State<HillshadeLayerPage> {
  HillshadeStyleLayer? _layer;
  HillshadeMethod _method = HillshadeMethod.standard;
  var _direction = 335.0;
  var _exaggeration = 0.5;
  HillshadeIlluminationAnchor _anchor = .viewport;
  Color _shadow = _shadows.first;
  Color _highlight = _highlights.first;
  Color _accent = _accents.first;

  static const _shadows = [
    Color(0xFF1A2F66),
    Color(0xFF3E2723),
    Color(0xFF000000),
  ];
  static const _highlights = [
    Color(0xFFFFFFFF),
    Color(0xFFFFF3C4),
    Color(0xFFB3E5FC),
  ];
  static const _accents = [
    Color(0xFF000000),
    Color(0xFF8D4E2A),
    Color(0xFF285DAA),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A hillshade layer shades the elevation of a raster-dem source as if '
        'the sun shone on it, below the roads and labels of the style. The '
        'accent color shades the steepest slopes of the standard method. '
        'Rotate the map to see the illumination anchor.',
      ),
      options: [
        OptionChoice<HillshadeMethod>(
          label: 'Method',
          values: {
            for (final method in HillshadeMethod.values) method: method.name,
          },
          selected: _method,
          onChanged: (value) {
            setState(() => _method = value);
            _layer?.method = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Light from',
          value: _direction,
          min: 0,
          max: 359,
          format: (value) => '${value.round()}°',
          onChanged: (value) {
            setState(() => _direction = value);
            _layer?.illuminationDirection = .literal([value]);
          },
        ),
        OptionSlider(
          label: 'Exaggeration',
          value: _exaggeration,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _exaggeration = value);
            _layer?.exaggeration = .literal(value);
          },
        ),
        OptionChoice<HillshadeIlluminationAnchor>(
          label: 'Light turns with',
          values: const {
            HillshadeIlluminationAnchor.viewport: 'The screen',
            HillshadeIlluminationAnchor.map: 'The map',
          },
          selected: _anchor,
          onChanged: (value) {
            setState(() => _anchor = value);
            _layer?.illuminationAnchor = .literal(value);
          },
        ),
        const OptionHeading('Colors'),
        OptionColors(
          label: 'Shadow',
          colors: _shadows,
          selected: _shadow,
          onChanged: (value) {
            setState(() => _shadow = value);
            _layer?.shadowColor = .literal([value]);
          },
        ),
        OptionColors(
          label: 'Highlight',
          colors: _highlights,
          selected: _highlight,
          onChanged: (value) {
            setState(() => _highlight = value);
            _layer?.highlightColor = .literal([value]);
          },
        ),
        OptionColors(
          label: 'Accent',
          colors: _accents,
          selected: _accent,
          onChanged: (value) {
            setState(() => _accent = value);
            _layer?.accentColor = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            // The Grand Canyon.
            center: Geographic(lon: -112.12, lat: 36.1),
            zoom: 10.5,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain('dem'));
    final layer = HillshadeStyleLayer(
      id: 'hillshade',
      sourceId: 'dem',
      method: .literal(_method),
      illuminationDirection: .literal([_direction]),
      exaggeration: .literal(_exaggeration),
      illuminationAnchor: .literal(_anchor),
      shadowColor: .literal([_shadow]),
      highlightColor: .literal([_highlight]),
      accentColor: .literal(_accent),
    );
    // Below the roads and labels: right above the water of the style.
    await style.layers.add(layer, belowLayerId: 'waterway');
    _layer = layer;
  }
}
