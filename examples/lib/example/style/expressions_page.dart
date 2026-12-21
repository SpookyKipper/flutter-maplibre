import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Data-driven colors and a filter that reads the global state.
@immutable
class ExpressionsPage extends StatefulWidget {
  const ExpressionsPage({super.key});

  @override
  State<ExpressionsPage> createState() => _ExpressionsPageState();
}

enum _ColorBy { magnitude, classes, age }

/// The time span of the earthquakes, in milliseconds since the epoch.
const _firstQuake = 1504828800000; // 2017-09-08
const _lastQuake = 1507420800000; // 2017-10-08

class _ExpressionsPageState extends State<ExpressionsPage> {
  CircleStyleLayer? _layer;
  _ColorBy _colorBy = .magnitude;
  var _minMagnitude = 2.0;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Expressions compute a property per feature from its data. The color '
        'interpolates the magnitude, steps through classes of it, or fades '
        'with the age of the earthquake. The filter compares the magnitude '
        'with "minMagnitude" of the global state, so changing it filters '
        'without touching the layer.',
      ),
      options: [
        OptionChoice<_ColorBy>(
          label: 'Color by',
          values: const {
            _ColorBy.magnitude: 'Magnitude',
            _ColorBy.classes: 'Classes',
            _ColorBy.age: 'Age',
          },
          selected: _colorBy,
          onChanged: (value) {
            setState(() => _colorBy = value);
            _layer?.color = _color(value);
          },
        ),
        OptionSlider(
          label: 'Minimum magnitude',
          value: _minMagnitude,
          min: 0,
          max: 6,
          divisions: 12,
          onChanged: (value) => setState(() => _minMagnitude = value),
        ),
      ],
      body: MapLibreMap(
        options: MapOptions(
          style: ExampleData.dark,
          // The filter of the layer reads it.
          globalState: {'minMagnitude': _minMagnitude},
          initCamera: const CameraUpdate.position(
            center: Geographic(lon: 118, lat: -3),
            zoom: 2.5,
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
      filter: .greaterThanOrEqual(
        .get('mag').asNumber(),
        .globalState('minMagnitude').asNumber(),
      ),
      radius: .interpolate(const .exponential(1.6), .get('mag').asNumber(), {
        0: const .literal(2),
        7: const .literal(24),
      }),
      color: _color(_colorBy),
      opacity: const .literal(0.85),
      strokeColor: const .literal(Color(0x80FFFFFF)),
      strokeWidth: const .literal(0.5),
    );
    await style.layers.add(layer);
    _layer = layer;
  }

  static Expression<Color> _color(_ColorBy colorBy) => switch (colorBy) {
    _ColorBy.magnitude => .interpolate(
      const .linear(),
      .get('mag').asNumber(),
      {
        1: const .literal(Color(0xFF95BEFA)),
        3: const .literal(Color(0xFF285DAA)),
        4.5: const .literal(Color(0xFFEF8A62)),
        6: const .literal(Color(0xFFB2182B)),
      },
    ),
    _ColorBy.classes => .step(
      .get('mag').asNumber(),
      const .literal(Color(0xFF95BEFA)),
      {
        2.5: const .literal(Color(0xFF5B8EDB)),
        4: const .literal(Color(0xFFF2B33D)),
        5.5: const .literal(Color(0xFFB2182B)),
      },
    ),
    _ColorBy.age => .interpolate(const .linear(), .get('time').asNumber(), {
      _firstQuake: const .literal(Color(0xFF3A4255)),
      _lastQuake: const .literal(Color(0xFF95BEFA)),
    }),
  };
}
