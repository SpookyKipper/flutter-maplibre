import 'dart:math';

import 'package:geobase/geobase.dart' show SphericalGreatCircleExtension;
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// Flutter widgets as planes on great-circle routes around a globe.
final flightsShowcase = Showcase(
  id: 'flights',
  title: 'Flights on the globe',
  description:
      'Planes as Flutter widgets fly great-circle routes around a globe. '
      'Tap a plane for its card.',
  scenes: _scenes,
  map: (scene, revision) => _FlightsMap(scene: scene, revision: revision),
);

const _scenes = [
  Scene(
    title: 'Over the Atlantic',
    caption:
        'Each plane is a widget of a WidgetLayer that follows the globe as '
        'it turns.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -25, lat: 38),
      zoom: 2,
      bearing: 0,
      pitch: 0,
    ),
  ),
  Scene(
    title: 'Behind the horizon',
    caption:
        'Planes on the far side of the globe leave the widget tree, so they '
        'never show through the planet.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 70, lat: 30),
      zoom: 1.8,
      bearing: 0,
      pitch: 45,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 7)),
  ),
];

/// A route between two airports.
class _Route {
  const _Route(this.code, this.from, this.to, this.fromName, this.toName);

  final String code;
  final Geographic from;
  final Geographic to;
  final String fromName;
  final String toName;
}

const _fra = Geographic(lon: 8.57, lat: 50.03);
const _jfk = Geographic(lon: -73.78, lat: 40.64);
const _sin = Geographic(lon: 103.99, lat: 1.36);
const _syd = Geographic(lon: 151.18, lat: -33.95);
const _gru = Geographic(lon: -46.47, lat: -23.43);
const _jnb = Geographic(lon: 28.24, lat: -26.13);
const _dxb = Geographic(lon: 55.36, lat: 25.25);
const _nrt = Geographic(lon: 140.39, lat: 35.77);
const _lax = Geographic(lon: -118.41, lat: 33.94);
const _lhr = Geographic(lon: -0.46, lat: 51.47);

const _routes = [
  _Route('ML 101', _fra, _jfk, 'Frankfurt', 'New York'),
  _Route('ML 202', _lhr, _sin, 'London', 'Singapore'),
  _Route('ML 303', _dxb, _syd, 'Dubai', 'Sydney'),
  _Route('ML 404', _jfk, _gru, 'New York', 'São Paulo'),
  _Route('ML 505', _lhr, _jnb, 'London', 'Johannesburg'),
  _Route('ML 606', _fra, _nrt, 'Frankfurt', 'Tokyo'),
  _Route('ML 707', _lax, _jfk, 'Los Angeles', 'New York'),
  _Route('ML 808', _sin, _syd, 'Singapore', 'Sydney'),
  _Route('ML 909', _gru, _jnb, 'São Paulo', 'Johannesburg'),
  _Route('ML 111', _dxb, _fra, 'Dubai', 'Frankfurt'),
];

class _FlightsMap extends ShowcaseMap {
  const _FlightsMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_FlightsMap> createState() => _FlightsMapState();
}

class _FlightsMapState extends State<_FlightsMap>
    with SceneCamera, SingleTickerProviderStateMixin {
  late final _clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 60),
  )..repeat();
  int? _selected;

  /// The routes as lines along great circles.
  static final List<Feature<LineString>> _lines = [
    for (final route in _routes)
      Feature(
        geometry: LineString.from([
          for (var i = 0; i <= 64; i++)
            route.from.spherical.intermediatePointTo(
              route.to,
              fraction: i / 64,
            ),
        ]),
      ),
  ];

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return MapLibreMap(
      options: MapOptions(
        gestures: ShowcaseGestures.of(context),
        style: ExampleData.dark,
        maxPitch: const .fixed(80),
        bearingLimit: const .free(),
        initCamera: widget.initCamera,
      ),
      onMapCreated: onMapCreated,
      onStyleLoaded: _onStyleLoaded,
      onClick: (_) => setState(() => _selected = null),
      layers: [
        PolylineLayer(
          polylines: _lines,
          color: const .literal(Color(0xAA95BEFA)),
          width: const .literal(1.5),
          dashArray: const .literal([2, 2]),
        ),
      ],
      children: [
        AnimatedBuilder(
          animation: _clock,
          builder: (context, _) => WidgetLayer(
            allowInteraction: true,
            markers: [
              for (final (i, route) in _routes.indexed) _plane(i, route),
            ],
          ),
        ),
        if (selected != null)
          Positioned(
            top: 12 + ShowcaseInset.topOf(context),
            left: 12,
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, _) => _FlightCard(
                route: _routes[selected],
                progress: _progressOf(selected),
                onClose: () => setState(() => _selected = null),
              ),
            ),
          ),
        const SourceAttribution(),
      ],
    );
  }

  /// How far the plane on route [index] is, from 0 to 1. Each plane starts
  /// at another time, so that they spread over their routes.
  double _progressOf(int index) => (_clock.value + index * 0.37) % 1;

  Marker _plane(int index, _Route route) {
    final progress = _progressOf(index);
    final position = route.from.spherical.intermediatePointTo(
      route.to,
      fraction: progress,
    );
    final heading = position.spherical.initialBearingTo(route.to);
    final selected = index == _selected;
    return Marker(
      point: position,
      size: const Size.square(30),
      child: GestureDetector(
        onTap: () => setState(() => _selected = index),
        child: Transform.rotate(
          angle: _screenAngle(position, heading),
          child: Icon(
            Icons.flight,
            size: 30,
            color: selected ? const Color(0xFFF2B33D) : Colors.white,
            shadows: const [Shadow(blurRadius: 6)],
          ),
        ),
      ),
    );
  }

  /// The angle on the screen, clockwise from up, of a plane at [position]
  /// that flies toward [heading]. On a globe, north points another way on
  /// the screen at each point, most of all near the edge of the planet, so
  /// the angle comes from the screen positions of the plane and a point
  /// ahead of it.
  double _screenAngle(Geographic position, double heading) {
    final controller = this.controller;
    if (controller == null) return heading * degree2Radian;
    final ahead = position.spherical.destinationPoint(
      distance: 50000,
      bearing: heading,
    );
    final [from, to] = controller.toScreenLocations([position, ahead]);
    final direction = to - from;
    return atan2(direction.dx, -direction.dy);
  }

  void _onStyleLoaded(StyleController style) {
    style
      ..setProjection(const .literal(.globe))
      ..sky.skyColor = const .literal(Color(0xFF111725))
      ..sky.horizonColor = const .literal(Color(0xFF285DAA))
      ..sky.atmosphereBlend = const .literal(0.8);
  }
}

class _FlightCard extends StatelessWidget {
  const _FlightCard({
    required this.route,
    required this.progress,
    required this.onClose,
  });

  final _Route route;
  final double progress;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final distance = route.from.spherical.distanceTo(route.to) / 1000;
    return SizedBox(
      width: 260,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.flight_takeoff, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(route.code, style: theme.textTheme.titleMedium),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: onClose,
                  ),
                ],
              ),
              Text('${route.fromName} to ${route.toName}'),
              Text(
                '${distance.round()} km great-circle distance',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: progress),
            ],
          ),
        ),
      ),
    );
  }
}
