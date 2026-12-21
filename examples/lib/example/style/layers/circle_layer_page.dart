import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Earthquakes as circles, sized and colored by their magnitude.
@immutable
class CircleLayerPage extends StatefulWidget {
  const CircleLayerPage({super.key});

  @override
  State<CircleLayerPage> createState() => _CircleLayerPageState();
}

class _CircleLayerPageState extends State<CircleLayerPage> {
  CircleStyleLayer? _layer;
  var _scale = 1.0;
  var _byMagnitude = true;
  var _opacity = 0.8;
  var _blur = 0.0;
  var _strokeWidth = 1.0;
  Color _strokeColor = _white;
  CirclePitchAlignment _pitchAlignment = .viewport;

  static const _white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The radius and the color are expressions of the magnitude of each '
        'earthquake, the radius also of the zoom level. Every option sets '
        'one paint property of the layer, which the map shows at once. Tilt '
        'the map to see the pitch alignment.',
      ),
      options: [
        OptionSlider(
          label: 'Size',
          value: _scale,
          min: 0.5,
          max: 2,
          onChanged: (value) {
            setState(() => _scale = value);
            // The layer on the map is its own controller.
            _layer?.radius = _radius(value);
          },
        ),
        OptionSwitch(
          label: 'Color by magnitude',
          value: _byMagnitude,
          onChanged: (value) {
            setState(() => _byMagnitude = value);
            _layer?.color = _color(value);
          },
        ),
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
          label: 'Blur',
          value: _blur,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _blur = value);
            _layer?.blur = .literal(value);
          },
        ),
        const OptionHeading('Stroke'),
        OptionSlider(
          label: 'Stroke width',
          value: _strokeWidth,
          min: 0,
          max: 5,
          format: (value) => '${value.toStringAsFixed(1)} px',
          onChanged: (value) {
            setState(() => _strokeWidth = value);
            _layer?.strokeWidth = .literal(value);
          },
        ),
        OptionColors(
          label: 'Stroke color',
          colors: const [_white, Color(0xFF111725), Color(0xFF285DAA)],
          selected: _strokeColor,
          onChanged: (value) {
            setState(() => _strokeColor = value);
            _layer?.strokeColor = .literal(value);
          },
        ),
        OptionChoice<CirclePitchAlignment>(
          label: 'Pitch alignment',
          values: const {
            CirclePitchAlignment.viewport: 'Facing the screen',
            CirclePitchAlignment.map: 'Flat on the map',
          },
          selected: _pitchAlignment,
          onChanged: (value) {
            setState(() => _pitchAlignment = value);
            _layer?.pitchAlignment = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: -71.5, lat: -30),
            zoom: 4.5,
            pitch: 40,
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
    final layer = CircleStyleLayer(
      id: 'earthquakes',
      sourceId: 'earthquakes',
      radius: _radius(_scale),
      color: _color(_byMagnitude),
      opacity: .literal(_opacity),
      blur: .literal(_blur),
      strokeColor: .literal(_strokeColor),
      strokeWidth: .literal(_strokeWidth),
      pitchAlignment: .literal(_pitchAlignment),
    );
    await style.layers.add(layer);
    _layer = layer;
  }

  /// The color by magnitude, or one color.
  static Expression<Color> _color(bool byMagnitude) => byMagnitude
      ? .interpolate(const .linear(), .get('mag').asNumber(), {
          1: const .literal(Color(0xFF95BEFA)),
          3: const .literal(Color(0xFF285DAA)),
          4.5: const .literal(Color(0xFFEF8A62)),
          6: const .literal(Color(0xFFB2182B)),
        })
      : const .literal(Color(0xFF285DAA));

  /// The radius by magnitude, larger when zoomed in, times [scale].
  static Expression<num> _radius(double scale) =>
      .interpolate(const .linear(), .zoom(), {
        3: .product([.get('mag').asNumber(), .literal(1.2 * scale)]),
        10: .product([.get('mag').asNumber(), .literal(6 * scale)]),
      });
}
