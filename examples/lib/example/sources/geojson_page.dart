import 'dart:async';
import 'dart:math';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// GeoJSON sources from a URL, from data, and with data that changes.
@immutable
class GeoJsonPage extends StatefulWidget {
  const GeoJsonPage({super.key});

  @override
  State<GeoJsonPage> createState() => _GeoJsonPageState();
}

class _GeoJsonPageState extends State<GeoJsonPage> {
  StyleController? _style;
  Timer? _timer;
  var _live = true;
  var _tick = 0;

  /// The points that taps added.
  final _tapped = <Geographic>[];

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The countries come from a URL, and a filter keeps South America. The '
        'circle in the middle is data of '
        'the app. The orange point moves: updateGeoJsonData replaces the data '
        'of its source ten times a second. Tap the map to add points to a '
        'source of their own.',
      ),
      options: [
        OptionSwitch(
          label: 'Move the point',
          value: _live,
          onChanged: (value) {
            setState(() => _live = value);
            _restartTimer();
          },
        ),
        OptionStatus('${_tapped.length} points added by taps'),
        OptionButtons(
          children: [
            OutlinedButton.icon(
              onPressed: _tapped.isEmpty
                  ? null
                  : () {
                      setState(_tapped.clear);
                      _updateTapped();
                    },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Clear points'),
            ),
          ],
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: -60, lat: -22),
            zoom: 2.6,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        onClick: (event) {
          setState(() => _tapped.add(event.point));
          _updateTapped();
        },
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    // From a URL.
    await style.sources.add(
      const GeoJsonSource.url(id: 'countries', url: ExampleData.countries),
    );
    await style.layers.add(
      LineStyleLayer(
        id: 'countries',
        sourceId: 'countries',
        // Only South America.
        filter: .equal(.get('CONTINENT'), const .literal('South America')),
        color: const .literal(Brand.blue),
        width: const .literal(1),
      ),
    );
    // From data of the app.
    await style.sources.add(
      GeoJsonSource.data(
        id: 'circle',
        data: .json({
          'type': 'Polygon',
          'coordinates': [_circle(const Geographic(lon: -60, lat: -15), 6)],
        }),
      ),
    );
    await style.layers.add(
      FillStyleLayer(
        id: 'circle',
        sourceId: 'circle',
        color: const .literal(Brand.lightBlue),
        opacity: const .literal(0.4),
      ),
    );
    // Data that changes.
    await style.sources.add(
      GeoJsonSource.data(id: 'moving', data: .json(_movingPoint())),
    );
    await style.layers.add(
      CircleStyleLayer(
        id: 'moving',
        sourceId: 'moving',
        radius: const .literal(8),
        color: const .literal(Color(0xFFF2B33D)),
        strokeColor: const .literal(Color(0xFFFFFFFF)),
        strokeWidth: const .literal(2),
      ),
    );
    await style.sources.add(
      GeoJsonSource.data(id: 'tapped', data: .json(_tappedPoints())),
    );
    await style.layers.add(
      CircleStyleLayer(
        id: 'tapped',
        sourceId: 'tapped',
        radius: const .literal(6),
        color: const .literal(Brand.blue),
        strokeColor: const .literal(Color(0xFFFFFFFF)),
        strokeWidth: const .literal(2),
      ),
    );
    if (!mounted) return;
    // Set last, so that updates only go to sources that exist. Taps before
    // that land in the initial data of 'tapped'.
    _style = style;
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (!_live || _style == null) return;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) {
      _tick++;
      unawaited(
        _style?.sources.updateGeoJsonData('moving', .json(_movingPoint())),
      );
    });
  }

  void _updateTapped() => unawaited(
    _style?.sources.updateGeoJsonData('tapped', .json(_tappedPoints())),
  );

  /// A point that circles the middle of South America.
  Map<String, Object?> _movingPoint() {
    final angle = _tick / 100 * 2 * pi;
    return {
      'type': 'Point',
      'coordinates': [-60 + 14 * cos(angle), -15 + 12 * sin(angle)],
    };
  }

  Map<String, Object?> _tappedPoints() => {
    'type': 'MultiPoint',
    'coordinates': [
      for (final point in _tapped) [point.lon, point.lat],
    ],
  };

  /// A ring of [radius] degrees of longitude around [center].
  static List<List<double>> _circle(Geographic center, double radius) => [
    for (var i = 0; i <= 64; i++)
      [
        center.lon + radius * cos(i / 64 * 2 * pi),
        center.lat + radius * 0.75 * sin(i / 64 * 2 * pi),
      ],
  ];
}
