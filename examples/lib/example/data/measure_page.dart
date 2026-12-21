import 'package:geobase/geobase.dart' show SphericalGreatCircleExtension;
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Measures the length of a path of tapped points.
@immutable
class MeasurePage extends StatefulWidget {
  const MeasurePage({super.key});

  @override
  State<MeasurePage> createState() => _MeasurePageState();
}

class _MeasurePageState extends State<MeasurePage> {
  final _points = <Geographic>[];

  /// The length of the path in meters, along great circles.
  double get _length {
    var meters = 0.0;
    for (var i = 1; i < _points.length; i++) {
      meters += _points[i - 1].spherical.distanceTo(_points[i]);
    }
    return meters;
  }

  @override
  Widget build(BuildContext context) {
    final length = _length;
    return ExampleScaffold(
      info: const Text(
        'Tap the map to add points. A polyline and '
        'a circle layer draw the path, and geobase sums the great-circle '
        'distances between the points.',
      ),
      options: [
        OptionStatus(
          _points.length < 2
              ? 'Tap at least two points.'
              : length < 1000
              ? 'Distance: ${length.round()} m'
              : 'Distance: ${(length / 1000).toStringAsFixed(2)} km',
        ),
        OptionButtons(
          children: [
            OutlinedButton.icon(
              onPressed: _points.isEmpty
                  ? null
                  : () => setState(_points.removeLast),
              icon: const Icon(Icons.undo),
              label: const Text('Undo'),
            ),
            OutlinedButton.icon(
              onPressed: _points.isEmpty ? null : () => setState(_points.clear),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear'),
            ),
          ],
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 151.21, lat: -33.855),
            zoom: 12,
          ),
        ),
        onClick: (event) => setState(() => _points.add(event.point)),
        layers: [
          if (_points.length > 1)
            PolylineLayer(
              // A copy: geobase keeps a view of the list it is given, so a
              // line of `_points` itself would change along with it, and
              // the layer would see no change to draw.
              polylines: [Feature(geometry: LineString.from(List.of(_points)))],
              color: const .literal(Brand.blue),
              width: const .literal(3),
              dashArray: const .literal([2, 1]),
            ),
          CircleLayer(
            points: [
              for (final point in _points) Feature(geometry: Point(point)),
            ],
            color: const .literal(Color(0xFFFFFFFF)),
            radius: const .literal(6),
            strokeColor: const .literal(Brand.blue),
            strokeWidth: const .literal(3),
          ),
        ],
        children: const [MapScalebar(), SourceAttribution()],
      ),
    );
  }
}
