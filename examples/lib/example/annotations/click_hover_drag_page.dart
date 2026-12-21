import 'package:http/http.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Annotation layers that react to taps, the mouse and drags.
@immutable
class ClickHoverDragPage extends StatefulWidget {
  const ClickHoverDragPage({super.key});

  @override
  State<ClickHoverDragPage> createState() => _ClickHoverDragPageState();
}

class _ClickHoverDragPageState extends State<ClickHoverDragPage> {
  static const _color = Color(0xFF285DAA);

  /// The polygons of the US states, one per part of a state.
  late final Future<List<Feature<Polygon>>> _states = _loadStates();

  final _pins = <Feature<Point>>[
    const Feature(geometry: Point(Geographic(lon: -104.99, lat: 39.74))),
    const Feature(geometry: Point(Geographic(lon: -87.63, lat: 41.88))),
    const Feature(geometry: Point(Geographic(lon: -95.37, lat: 29.76))),
  ];

  final _circles = <Feature<Point>>[
    const Feature(geometry: Point(Geographic(lon: -118.24, lat: 34.05))),
    const Feature(geometry: Point(Geographic(lon: -77.04, lat: 38.91))),
  ];

  String? _hovered;
  String? _selected;
  String _status = 'Hover over a state, tap one, or drag a marker or circle.';

  static Future<List<Feature<Polygon>>> _loadStates() async {
    final response = await get(Uri.parse(ExampleData.usStates));
    if (response.statusCode != 200) {
      throw Exception('Loading the states failed: ${response.statusCode}');
    }
    return [
      for (final state in FeatureCollection.parse(response.body).features)
        // A layer of polygons takes a feature per polygon, so states of
        // several parts, such as Hawaii, become several features.
        for (final polygon in switch (state.geometry) {
          final Polygon polygon => [polygon],
          final MultiPolygon multi => multi.polygons,
          _ => const <Polygon>[],
        })
          Feature(
            geometry: polygon,
            properties: {'name': state.properties['STATE_NAME']},
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'onClick, onEnter and onLeave of a layer report its features under '
        'the pointer. With draggable: true, users drag features; onDragEnd '
        'reports where they dropped them.',
      ),
      options: [
        OptionStatus(
          [
            if (_hovered != null) 'Hovered: $_hovered',
            if (_selected != null) 'Selected: $_selected',
            _status,
          ].join('\n'),
        ),
      ],
      body: FutureBuilder(
        future: _states,
        builder: (context, snapshot) {
          if (snapshot.error case final error?) {
            return Center(child: Text('$error'));
          }
          final states = snapshot.data ?? const <Feature<Polygon>>[];
          return MapLibreMap(
            options: const MapOptions(
              style: ExampleData.positron,
              initCamera: CameraUpdate.position(
                zoom: 3,
                center: Geographic(lon: -97, lat: 38.5),
              ),
            ),
            layers: [
              PolygonLayer(
                polygons: states,
                color: const .literal(_color),
                opacity: const .literal(0.25),
                outlineColor: const .literal(_color),
                onEnter: (event) =>
                    setState(() => _hovered = _name(states[event.index])),
                onLeave: (event) => setState(() {
                  if (_hovered == _name(states[event.index])) _hovered = null;
                }),
                onClick: (event) =>
                    setState(() => _selected = _name(states[event.index])),
              ),
              // Every part of the hovered and the selected state, drawn
              // opaque.
              PolygonLayer(
                polygons: [
                  for (final state in states)
                    if (_name(state) case final name
                        when name == _hovered || name == _selected)
                      state,
                ],
                color: const .literal(Color(0xFF95BEFA)),
                outlineColor: const .literal(_color),
              ),
              CircleLayer(
                points: _circles,
                color: .literal(const Color(0xFFF2B33D).withValues(alpha: 0.8)),
                radius: const .literal(16),
                strokeColor: const .literal(Colors.white),
                strokeWidth: const .literal(2),
                draggable: true,
                onDragStart: (event) =>
                    setState(() => _status = 'Dragging a circle.'),
                onDragEnd: (event) => _drop(_circles, event, 'circle'),
              ),
              // The hint of the circles. It moves to a circle once it is
              // dropped.
              MarkerLayer(
                points: _circles,
                textField: const .literal('Drag me'),
                textFont: const .literal(ExampleData.font),
                textSize: const .literal(13),
                textOffset: const .literal(Offset(0, 1.8)),
                textHaloColor: const .literal(Colors.white),
                textHaloWidth: const .literal(1.5),
                textAllowOverlap: const .literal(true),
              ),
              MarkerLayer(
                points: _pins,
                // A hint on the map says what users can do.
                textField: const .literal('Drag me'),
                textFont: const .literal(ExampleData.font),
                textSize: const .literal(13),
                textHaloColor: const .literal(Colors.white),
                textHaloWidth: const .literal(1.5),
                textAllowOverlap: const .literal(true),
                iconAllowOverlap: const .literal(true),
                icon: const .iconData(
                  Icons.location_on,
                  color: Color(0xFFD32F2F),
                ),
                iconAnchor: const .literal(IconAnchor.bottom),
                textOffset: const .literal(Offset(0, 1)),
                draggable: true,
                onDragStart: (event) =>
                    setState(() => _status = 'Dragging a marker.'),
                onDragEnd: (event) => _drop(_pins, event, 'marker'),
              ),
            ],
            children: const [SourceAttribution(), MapControlButtons()],
          );
        },
      ),
    );
  }

  /// Saves the feature where it was dropped. The layer moves it while it is
  /// dragged, and puts it back unless the list has it at its new place.
  void _drop(
    List<Feature<Point>> features,
    LayerFeatureEvent event,
    String what,
  ) {
    final feature = features[event.index];
    final point = event.point;
    setState(() {
      features[event.index] = Feature(
        id: feature.id,
        geometry: Point(point),
        properties: feature.properties,
      );
      _status =
          'Dropped the $what at ${point.lat.toStringAsFixed(3)}, '
          '${point.lon.toStringAsFixed(3)}.';
    });
  }

  static String? _name(Feature<Polygon> state) =>
      state.properties['name'] as String?;
}
