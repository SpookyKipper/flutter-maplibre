import 'package:geobase/geobase.dart' show SphericalGreatCircleExtension;
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Switches the projection of the map, with circles of one size on the
/// ground that show how each projection draws them.
@immutable
class ProjectionPage extends StatefulWidget {
  const ProjectionPage({super.key});

  @override
  State<ProjectionPage> createState() => _ProjectionPageState();
}

enum _Projection {
  mercator(
    'Mercator',
    'A flat map. Circles far from the equator grow: Greenland looks as large '
        'as Africa.',
  ),
  globe(
    'Globe',
    'A sphere at low zoom levels, which turns into Mercator around zoom 12. '
        'Every circle has the same size.',
  ),
  interpolated(
    'Globe until zoom 3',
    'An expression of the zoom: a sphere below zoom 3, Mercator from zoom 5 '
        'and a blend between. Slide the zoom to watch the sphere unroll.',
  );

  const _Projection(this.label, this.description);

  final String label;
  final String description;
}

class _ProjectionPageState extends State<ProjectionPage> {
  StyleController? _style;
  MapController? _controller;
  _Projection _projection = .mercator;

  /// The zoom of the camera, for the slider. A notifier, so that a moving
  /// camera rebuilds only the slider.
  final _zoom = ValueNotifier<double>(_initZoom);

  static const _initZoom = 1.4;

  /// Circles with a radius of 800 km on three meridians: through Greenland,
  /// through Europe and Africa, and through India.
  static final List<Feature<Polygon>> _circles = [
    for (final lat in [-60.0, -30.0, 0.0, 30.0, 60.0, 75.0])
      for (final lon in [-40.0, 20.0, 80.0])
        Feature(
          geometry: _circle(Geographic(lon: lon, lat: lat), 800000),
        ),
  ];

  /// The circles and the equator.
  static final List<Layer> _layers = [
    PolygonLayer(
      polygons: _circles,
      color: .literal(const Color(0xFFE53935).withValues(alpha: 0.35)),
      outlineColor: const .literal(Color(0xFFB71C1C)),
    ),
    PolylineLayer(
      polylines: [
        Feature(
          geometry: LineString.from(const [
            Geographic(lon: -180, lat: 0),
            Geographic(lon: 0, lat: 0),
            Geographic(lon: 180, lat: 0),
          ]),
        ),
      ],
      color: const .literal(Brand.blue),
      width: const .literal(1.5),
      dashArray: const .literal([3, 2]),
    ),
  ];

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The projection is a property of the style. The red circles all have '
        'a radius of 800 km on the ground. Mercator stretches them towards '
        'the poles, a globe draws them at their real size. Globe is short '
        'for a vertical perspective that turns into Mercator when zoomed '
        'in, and an expression of the zoom picks other levels for that.',
      ),
      options: [
        OptionChoice<_Projection>(
          label: 'Projection',
          values: {for (final value in _Projection.values) value: value.label},
          selected: _projection,
          onChanged: (value) {
            setState(() => _projection = value);
            _style?.setProjection(_expression(value));
            if (value == .interpolated) _setZoom(4);
          },
        ),
        OptionStatus(_projection.description),
        ValueListenableBuilder(
          valueListenable: _zoom,
          builder: (context, zoom, _) => OptionSlider(
            label: 'Zoom',
            value: zoom.clamp(0, 8),
            min: 0,
            max: 8,
            onChanged: _setZoom,
          ),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 20, lat: 30),
            zoom: _initZoom,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onStyleLoaded: (style) {
          _style = style;
          style.setProjection(_expression(_projection));
        },
        onCameraMove: (event) => _zoom.value = event.camera.zoom,
        layers: _layers,
        children: const [MapScalebar(), SourceAttribution(), MapCompass()],
      ),
    );
  }

  void _setZoom(double zoom) {
    _zoom.value = zoom;
    _controller?.moveCamera(CameraUpdate.position(zoom: zoom));
  }

  static Expression<MapProjection> _expression(_Projection projection) =>
      switch (projection) {
        _Projection.mercator => const .literal(.mercator),
        _Projection.globe => const .literal(.globe),
        _Projection.interpolated => .interpolate(const .linear(), .zoom(), {
          3: const .literal(.verticalPerspective),
          5: const .literal(.mercator),
        }),
      };

  /// A circle of [radius] meters around [center] on the ground.
  static Polygon _circle(Geographic center, double radius) => Polygon.from([
    [
      for (var bearing = 0.0; bearing <= 360; bearing += 10)
        center.spherical.destinationPoint(distance: radius, bearing: bearing),
    ],
  ]);
}
