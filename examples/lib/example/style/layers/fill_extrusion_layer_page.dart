import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// A floor plan extruded from GeoJSON, with a night mode in the global state.
@immutable
class FillExtrusionLayerPage extends StatefulWidget {
  const FillExtrusionLayerPage({super.key});

  @override
  State<FillExtrusionLayerPage> createState() => _FillExtrusionLayerPageState();
}

class _FillExtrusionLayerPageState extends State<FillExtrusionLayerPage> {
  StyleController? _style;
  FillExtrusionStyleLayer? _layer;
  var _night = false;
  var _opacity = 0.5;
  var _height = 1.0;
  var _verticalGradient = true;
  var _roomColors = true;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Each room is a polygon with a color, a height and a base height. '
        'The night mode is a global state that the color expression reads, '
        'and the light of the style changes with it. The other options set '
        'paint properties of the layer.',
      ),
      options: [
        OptionSwitch(label: 'Night', value: _night, onChanged: _setNight),
        OptionSlider(
          label: 'Opacity',
          value: _opacity,
          min: 0.1,
          max: 1,
          onChanged: (value) {
            setState(() => _opacity = value);
            _layer?.opacity = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Height',
          value: _height,
          min: 0.2,
          max: 3,
          format: (value) => '× ${value.toStringAsFixed(1)}',
          onChanged: (value) {
            setState(() => _height = value);
            _layer
              ?..height = _scaled('height', value)
              ..base = _scaled('base_height', value);
          },
        ),
        OptionSwitch(
          label: 'Room colors',
          subtitle: 'The color property of each room, or one color',
          value: _roomColors,
          onChanged: (value) {
            setState(() => _roomColors = value);
            _layer?.color = _colorOf(value);
          },
        ),
        OptionSwitch(
          label: 'Vertical gradient',
          subtitle: 'Darker towards the ground',
          value: _verticalGradient,
          onChanged: (value) {
            setState(() => _verticalGradient = value);
            _layer?.verticalGradient = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: MapOptions(
          style: ExampleData.positron,
          // The layer reads it with Expression.globalState.
          globalState: {'night': _night},
          initCamera: const CameraUpdate.position(
            center: Geographic(lon: -87.61694, lat: 41.86625),
            zoom: 16.5,
            pitch: 50,
            bearing: 20,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  void _setNight(bool night) {
    setState(() => _night = night);
    // The light is part of the style, so it changes on the style.
    _style?.light
      ?..colorTransition = const StyleTransition(duration: Duration(seconds: 1))
      ..color = .literal(night ? const Color(0xFF8090FF) : Colors.white)
      ..intensity = .literal(night ? 0.2 : 0.5);
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    _style = style;
    await style.sources.add(
      const GeoJsonSource.url(
        id: 'floorplan',
        url: 'https://maplibre.org/maplibre-gl-js/docs/assets/indoor-3d-map.geojson',
      ),
    );
    final layer = FillExtrusionStyleLayer(
      id: 'room-extrusion',
      sourceId: 'floorplan',
      color: _colorOf(_roomColors),
      height: _scaled('height', _height),
      base: _scaled('base_height', _height),
      verticalGradient: .literal(_verticalGradient),
      // See through the walls.
      opacity: .literal(_opacity),
    );
    await style.layers.add(layer);
    _layer = layer;
  }

  /// The color of each room or one color, or a dark gray at night.
  static Expression<Color> _colorOf(bool roomColors) => .select(
    [
      (
        Expression.equal(.globalState('night'), const .literal(true)),
        const .literal(Color(0xFF404050)),
      ),
    ],
    fallback: roomColors
        ? .get('color').convertToColor()
        : const .literal(Color(0xFF95BEFA)),
  );

  /// The number [property] of each room times [scale].
  static Expression<num> _scaled(String property, double scale) =>
      .product([.get(property).asNumber(), .literal(scale)]);
}
