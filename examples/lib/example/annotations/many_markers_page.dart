import 'dart:math';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Many points at once, to compare annotation layers and widgets under
/// load.
@immutable
class ManyMarkersPage extends StatefulWidget {
  const ManyMarkersPage({super.key});

  @override
  State<ManyMarkersPage> createState() => _ManyMarkersPageState();
}

enum _Kind { circles, markers, widgets }

class _ManyMarkersPageState extends State<ManyMarkersPage> {
  /// The counts to pick from.
  static const _counts = [100, 1000, 5000, 10000, 50000, 100000];

  var _count = 10000;
  _Kind _kind = _Kind.circles;
  var _seed = 0;
  late List<Feature<Point>> _points = _generate();
  Duration? _lastUpdate;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Circle and marker layers draw every point on the GPU and handle '
        'hundred thousands. Widgets of a WidgetLayer are laid out by Flutter '
        'every frame: fine for dozens, slow for thousands.',
      ),
      options: [
        OptionSlider(
          label: 'Points',
          value: _counts.indexOf(_count).toDouble(),
          min: 0,
          max: _counts.length - 1.0,
          divisions: _counts.length - 1,
          format: (value) => '${_counts[value.round()]}',
          onChanged: (value) => _update(count: _counts[value.round()]),
        ),
        OptionChoice<_Kind>(
          label: 'Drawn as',
          values: const {
            _Kind.circles: 'Circle layer',
            _Kind.markers: 'Marker layer',
            _Kind.widgets: 'Widgets',
          },
          selected: _kind,
          onChanged: (value) => setState(() => _kind = value),
        ),
        if (_kind == _Kind.widgets && _count > 1000)
          const OptionStatus(
            'More than about 1000 widgets make the app slow, and tens of '
            'thousands can block it for seconds.',
          ),
        OptionButtons(
          children: [
            OutlinedButton(
              onPressed: () => _update(seed: _seed + 1),
              child: const Text('New positions'),
            ),
          ],
        ),
        if (_lastUpdate case final duration?)
          OptionStatus(
            'Generated ${_points.length} points in '
            '${duration.inMilliseconds} ms.',
          ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 3.5,
            center: Geographic(lon: 10, lat: 50),
          ),
        ),
        layers: [
          if (_kind == _Kind.circles)
            CircleLayer(
              points: _points,
              color: const .literal(Color(0xFF285DAA)),
              radius: const .literal(3),
              strokeColor: const .literal(Colors.white),
              strokeWidth: const .literal(0.5),
            ),
          if (_kind == _Kind.markers)
            MarkerLayer(
              points: _points,
              icon: const .iconData(
                Icons.location_on,
                color: Color(0xFFD32F2F),
              ),
              iconSize: const .literal(0.5),
              iconAnchor: const .literal(IconAnchor.bottom),
              iconAllowOverlap: const .literal(true),
            ),
        ],
        children: [
          if (_kind == _Kind.widgets)
            WidgetLayer(
              markers: [
                for (final point in _points)
                  Marker(
                    point: Geographic.from(point.geometry!.position),
                    size: const Size.square(16),
                    child: const DecoratedBox(
                      decoration: BoxDecoration(
                        color: Color(0xFF285DAA),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          const SourceAttribution(),
        ],
      ),
    );
  }

  void _update({int? count, int? seed}) {
    final watch = Stopwatch()..start();
    setState(() {
      _count = count ?? _count;
      _seed = seed ?? _seed;
      _points = _generate();
      _lastUpdate = watch.elapsed;
    });
  }

  /// [_count] random points over Europe.
  List<Feature<Point>> _generate() {
    final random = Random(_seed);
    return List.generate(
      _count,
      (_) => Feature(
        geometry: Point(
          Geographic(
            lon: -10 + random.nextDouble() * 45,
            lat: 35 + random.nextDouble() * 30,
          ),
        ),
      ),
    );
  }
}
