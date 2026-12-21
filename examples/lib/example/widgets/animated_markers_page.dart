import 'dart:async';
import 'dart:math';

import 'package:geobase/geobase.dart' show SphericalGreatCircleExtension;
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class AnimatedMarkersPage extends StatefulWidget {
  const AnimatedMarkersPage({super.key});

  @override
  State<AnimatedMarkersPage> createState() => _AnimatedMarkersPageState();
}

/// How often the live feed sends new positions.
const _interval = Duration(seconds: 2);

/// Moves widget markers smoothly to new positions, like a map that tracks
/// the live locations of several vehicles.
///
/// A timer stands in for the live feed. On each update, an
/// [AnimationController] moves the markers from where they show to their
/// new positions, over the time until the next update. Only the
/// [WidgetLayer] rebuilds on each frame of the animation, in an
/// [AnimatedBuilder], not the map.
class _AnimatedMarkersPageState extends State<AnimatedMarkersPage>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, duration: _interval);
  late final Timer _feed;
  final _random = Random(1);

  /// The positions that the markers move from and to.
  List<Geographic> _from = _start;
  List<Geographic> _to = _start;

  /// The direction that each vehicle travels in, in degrees clockwise from
  /// north.
  final List<double> _headings = [
    for (var i = 0; i < _start.length; i++) i * 72.0,
  ];

  @override
  void initState() {
    super.initState();
    _feed = Timer.periodic(_interval, (_) => _onPositions(_nextPositions()));
  }

  @override
  void dispose() {
    _feed.cancel();
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A position feed sends new positions every few seconds. An '
        'AnimationController moves each marker along the great circle to its '
        'new position, so the markers glide instead of jumping, also across '
        'the antimeridian.',
      ),
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 3,
            center: Geographic(lon: 180, lat: 0),
          ),
        ),
        children: [
          AnimatedBuilder(
            animation: _animation,
            builder: (context, _) => WidgetLayer(
              markers: [
                for (final (i, to) in _to.indexed)
                  Marker(
                    // The great circle between the positions takes the
                    // short way, also across the antimeridian.
                    point: _from[i].spherical.intermediatePointTo(
                      to,
                      fraction: _animation.value,
                    ),
                    size: const Size.square(36),
                    // The top of the marker points north, so that the
                    // arrow turned by the heading points where the vehicle
                    // travels.
                    rotate: true,
                    child: Transform.rotate(
                      angle: _headings[i] * degree2Radian,
                      child: const Icon(
                        Icons.navigation,
                        color: Brand.blue,
                        size: 36,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // display the UI widgets above the widget markers.
          const SourceAttribution(),
        ],
      ),
    );
  }

  /// Animates the markers to [positions].
  void _onPositions(List<Geographic> positions) {
    // An update that arrives while the markers still move starts from
    // where they show, so that they never jump.
    _from = [
      for (final (i, to) in _to.indexed)
        _from[i].spherical.intermediatePointTo(to, fraction: _animation.value),
    ];
    _to = positions;
    _animation.forward(from: 0);
  }

  /// The next positions from the live feed: each vehicle turns a little and
  /// drives on 200 km, some of them across the antimeridian.
  List<Geographic> _nextPositions() {
    final positions = <Geographic>[];
    for (final (i, position) in _to.indexed) {
      var heading = _headings[i] + _random.nextDouble() * 40 - 20;
      // Turn around before the vehicle leaves the tropics.
      final north = cos(heading * degree2Radian);
      if ((position.lat > 20 && north > 0) ||
          (position.lat < -20 && north < 0)) {
        heading += 180;
      }
      _headings[i] = heading % 360;
      positions.add(
        position.spherical.destinationPoint(
          distance: 200000,
          bearing: _headings[i],
        ),
      );
    }
    return positions;
  }
}

/// Where the vehicles start, around the antimeridian.
const _start = [
  Geographic(lon: 175, lat: 5),
  Geographic(lon: 178, lat: -6),
  Geographic(lon: -177, lat: 2),
  Geographic(lon: -174, lat: -3),
  Geographic(lon: 179, lat: 10),
];
