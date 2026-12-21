import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Changes the style while annotations and app layers stay on the map.
@immutable
class StyleSwitchingPage extends StatefulWidget {
  const StyleSwitchingPage({super.key});

  @override
  State<StyleSwitchingPage> createState() => _StyleSwitchingPageState();
}

const Map<String, MapStyle> _styles = {
  'Liberty': ExampleData.liberty,
  'Positron': ExampleData.positron,
  'Dark': ExampleData.dark,
  'Satellite': ExampleData.satellite,
};

class _StyleSwitchingPageState extends State<StyleSwitchingPage> {
  var _style = 'Liberty';
  var _loads = 0;
  var _addAgain = true;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A new style replaces every source and layer of the old one. The '
        'annotation layers of MapLibreMap.layers belong to the widget, so the '
        'map adds them to each style again. Sources and style layers that '
        'the app added are gone: add them again in onStyleLoaded, like the '
        'blue area here.',
      ),
      options: [
        OptionChoice<String>(
          label: 'Style',
          values: {for (final name in _styles.keys) name: name},
          selected: _style,
          onChanged: (value) => setState(() => _style = value),
        ),
        OptionSwitch(
          label: 'Add the area again',
          subtitle: 'In onStyleLoaded',
          value: _addAgain,
          onChanged: (value) => setState(() => _addAgain = value),
        ),
        OptionStatus('Styles loaded: $_loads'),
      ],
      body: MapLibreMap(
        options: MapOptions(
          style: _styles[_style]!,
          initCamera: const CameraUpdate.position(
            center: Geographic(lon: -3.19, lat: 55.95),
            zoom: 11.5,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        layers: const [
          CircleLayer(
            points: [
              // Edinburgh Castle, Arthur's Seat and Leith.
              Feature(geometry: Point(Geographic(lon: -3.2008, lat: 55.9486))),
              Feature(geometry: Point(Geographic(lon: -3.1617, lat: 55.9441))),
              Feature(geometry: Point(Geographic(lon: -3.172, lat: 55.975))),
            ],
            radius: .literal(10),
            color: .literal(Color(0xFFF2B33D)),
            strokeColor: .literal(Color(0xFFFFFFFF)),
            strokeWidth: .literal(2),
          ),
          MarkerLayer(
            points: [
              Feature(
                // Calton Hill.
                geometry: Point(Geographic(lon: -3.1826, lat: 55.9553)),
                properties: {'name': 'An annotation'},
              ),
            ],
            icon: .iconData(Icons.location_on, color: Brand.blue),
            iconAnchor: .literal(IconAnchor.bottom),
            textField: .literal('{name}'),
            textFont: .literal(ExampleData.font),
            textOffset: .literal(Offset(0, 1)),
            textHaloColor: .literal(Color(0xFFFFFFFF)),
            textHaloWidth: .literal(1.5),
          ),
        ],
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    setState(() => _loads++);
    if (!_addAgain) return;
    await style.sources.add(
      const GeoJsonSource.data(
        id: 'area',
        data: .json({
          'type': 'Polygon',
          'coordinates': [
            // Holyrood Park.
            [
              [-3.1735, 55.952],
              [-3.156, 55.9505],
              [-3.146, 55.942],
              [-3.153, 55.935],
              [-3.17, 55.937],
              [-3.178, 55.945],
              [-3.1735, 55.952],
            ],
          ],
        }),
      ),
    );
    await style.layers.add(
      FillStyleLayer(
        id: 'area',
        sourceId: 'area',
        color: const .literal(Brand.blue),
        opacity: const .literal(0.5),
      ),
    );
  }
}
