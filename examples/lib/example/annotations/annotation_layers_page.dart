import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// The four declarative annotation layers: markers, circles, polylines and
/// polygons. A tap on the map adds to one of them.
///
/// The `type` URL parameter (`marker`, `circle`, `polyline`, `polygon`)
/// shows only that layer.
@immutable
class AnnotationLayersPage extends StatefulWidget {
  const AnnotationLayersPage({super.key});

  @override
  State<AnnotationLayersPage> createState() => _AnnotationLayersPageState();
}

enum _Type { marker, circle, polyline, polygon }

class _AnnotationLayersPageState extends State<AnnotationLayersPage> {
  Set<_Type> _visible = {..._Type.values};
  _Type _tapAdds = .marker;

  /// Whether the page read the type of its URL.
  var _readType = false;

  /// Sights of San Francisco.
  final _markers = <Feature<Point>>[
    const Feature(
      geometry: Point(Geographic(lon: -122.4783, lat: 37.8199)),
      properties: {'name': 'Golden Gate Bridge'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: -122.423, lat: 37.8267)),
      properties: {'name': 'Alcatraz'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: -122.4058, lat: 37.8024)),
      properties: {'name': 'Coit Tower'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: -122.3934, lat: 37.7955)),
      properties: {'name': 'Ferry Building'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: -122.4484, lat: 37.8029)),
      properties: {'name': 'Palace of Fine Arts'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: -122.4477, lat: 37.7544)),
      properties: {'name': 'Twin Peaks'},
    ),
  ];

  /// The turnarounds of the cable cars.
  final _circles = <Feature<Point>>[
    const Feature(geometry: Point(Geographic(lon: -122.4078, lat: 37.7849))),
    const Feature(geometry: Point(Geographic(lon: -122.4207, lat: 37.8066))),
    const Feature(geometry: Point(Geographic(lon: -122.4151, lat: 37.8050))),
    const Feature(geometry: Point(Geographic(lon: -122.3965, lat: 37.7937))),
    const Feature(geometry: Point(Geographic(lon: -122.4221, lat: 37.7905))),
  ];

  /// The Powell–Hyde cable car line, from Market Street to the bay.
  var _polyline = <Geographic>[
    const Geographic(lon: -122.4078, lat: 37.7849),
    const Geographic(lon: -122.4093, lat: 37.7900),
    const Geographic(lon: -122.4105, lat: 37.7955),
    const Geographic(lon: -122.4185, lat: 37.7944),
    const Geographic(lon: -122.4199, lat: 37.8010),
    const Geographic(lon: -122.4207, lat: 37.8066),
  ];

  /// Golden Gate Park.
  var _polygon = <Geographic>[
    const Geographic(lon: -122.5110, lat: 37.7713),
    const Geographic(lon: -122.4547, lat: 37.7742),
    const Geographic(lon: -122.4535, lat: 37.7665),
    const Geographic(lon: -122.5096, lat: 37.7637),
    const Geographic(lon: -122.5110, lat: 37.7713),
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only once: the URL changes again when the app leaves the page.
    if (_readType) return;
    _readType = true;
    final type = switch (GoRouterState.of(context)
        .uri
        .queryParameters['type']) {
      'marker' => _Type.marker,
      'circle' => _Type.circle,
      'polyline' => _Type.polyline,
      'polygon' => _Type.polygon,
      _ => null,
    };
    _visible = type == null ? {..._Type.values} : {type};
    _tapAdds = type ?? _Type.marker;
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Annotation layers are declarative: the map shows the features of '
        'the layers in MapLibreMap.layers, and a new list updates it. Here: '
        'sights of San Francisco as markers, the cable car turnarounds as '
        'circles, the Powell–Hyde line as a polyline and Golden Gate Park '
        'as a polygon. Tap the map to add to a layer.',
      ),
      options: [
        const OptionHeading('Layers'),
        for (final type in _Type.values)
          OptionSwitch(
            label: _labelOf(type),
            value: _visible.contains(type),
            onChanged: (value) => setState(
              () => value ? _visible.add(type) : _visible.remove(type),
            ),
          ),
        OptionChoice<_Type>(
          label: 'A tap adds',
          values: {for (final type in _Type.values) type: _labelOf(type)},
          selected: _tapAdds,
          onChanged: (value) => setState(() {
            _tapAdds = value;
            _visible.add(value);
          }),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 12.4,
            center: Geographic(lon: -122.44, lat: 37.79),
          ),
        ),
        onClick: (event) => setState(() => _add(event.point)),
        layers: [
          if (_visible.contains(_Type.polygon))
            PolygonLayer(
              polygons: [
                Feature(geometry: Polygon.from([_polygon])),
              ],
              color: .literal(const Color(0xFF4CAF50).withValues(alpha: 0.45)),
              outlineColor: const .literal(Color(0xFF2E7D32)),
            ),
          if (_visible.contains(_Type.polyline))
            PolylineLayer(
              polylines: [Feature(geometry: LineString.from(_polyline))],
              color: const .literal(Color(0xFF285DAA)),
              width: const .literal(4),
              dashArray: const .literal([2, 1]),
              // under the names of streets and places, whatever the style
              anchor: const .belowLabels(),
            ),
          if (_visible.contains(_Type.circle))
            CircleLayer(
              points: _circles,
              color: .literal(const Color(0xFFF2B33D).withValues(alpha: 0.7)),
              radius: const .literal(9),
              strokeColor: const .literal(Color(0xFFB27A12)),
              strokeWidth: const .literal(2),
            ),
          if (_visible.contains(_Type.marker))
            MarkerLayer(
              points: _markers,
              textField: const .literal('{name}'),
              textAllowOverlap: const .literal(true),
              iconAllowOverlap: const .literal(true),
              // The map adds the image, 48 logical pixels large, to every
              // style that loads.
              icon: const .iconData(
                Icons.location_on,
                color: Color(0xFFD32F2F),
              ),
              iconAnchor: const .literal(IconAnchor.bottom),
              textFont: const .literal(ExampleData.font),
              textSize: const .literal(13),
              iconSize: const .literal(0.75),
              textHaloColor: const .literal(Colors.white),
              textHaloWidth: const .literal(1.5),
              textOffset: const .literal(Offset(0, 1)),
            ),
        ],
        children: const [
          MapScalebar(),
          SourceAttribution(),
          MapControlButtons(),
        ],
      ),
    );
  }

  void _add(Geographic point) {
    switch (_tapAdds) {
      case _Type.marker:
        _markers.add(
          Feature(
            geometry: Point(point),
            properties: {'name': 'Marker ${_markers.length + 1}'},
          ),
        );
      case _Type.circle:
        _circles.add(Feature(geometry: Point(point)));
      case _Type.polyline:
        _polyline = [..._polyline, point];
      case _Type.polygon:
        // The ring stays closed: the new point goes before the last one.
        _polygon = [
          ..._polygon.sublist(0, _polygon.length - 1),
          point,
          _polygon.last,
        ];
    }
    _visible.add(_tapAdds);
  }

  static String _labelOf(_Type type) => switch (type) {
    _Type.marker => 'Markers',
    _Type.circle => 'Circles',
    _Type.polyline => 'Polylines',
    _Type.polygon => 'Polygons',
  };
}
