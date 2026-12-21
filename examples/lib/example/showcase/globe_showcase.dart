import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:maplibre_example/shared/starfield.dart';
import 'package:material_ui/material_ui.dart';

/// Satellite imagery on a globe in front of the stars, which turns into a
/// flat map when zoomed in.
final globeShowcase = Showcase(
  id: 'globe',
  title: 'Globe with atmosphere',
  description:
      'Satellite imagery on a globe in front of the stars. Zoomed in, the '
      'globe turns into a flat map.',
  scenes: _scenes,
  map: (scene, revision) => _GlobeMap(scene: scene, revision: revision),
);

const _scenes = [
  Scene(
    title: 'Planet Earth',
    caption:
        'The projection of the style draws a globe, and the sky a thin '
        'atmosphere around it. The stars are a Flutter widget behind the '
        'map.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 15, lat: 20),
      zoom: 1.6,
      bearing: 0,
      pitch: 0,
    ),
  ),
  Scene(
    title: 'Palm Jumeirah',
    caption:
        'The palm-shaped islands off Dubai. From zoom level 10 on, an '
        'interpolated projection turns the globe into a flat Mercator map.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 55.139, lat: 25.115),
      zoom: 12.6,
      bearing: -20,
      pitch: 40,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 8)),
    hold: Duration(seconds: 14),
  ),
  Scene(
    title: 'Whitsunday Islands',
    caption:
        'Satellite imagery of the Great Barrier Reef: white sand swirls '
        'into the turquoise water of Hill Inlet.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 149.03, lat: -20.26),
      zoom: 12.5,
      bearing: -30,
      pitch: 40,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 9)),
    hold: Duration(seconds: 14),
  ),
];

class _GlobeMap extends ShowcaseMap {
  const _GlobeMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_GlobeMap> createState() => _GlobeMapState();
}

class _GlobeMapState extends State<_GlobeMap> with SceneCamera {
  @override
  Widget build(BuildContext context) {
    // The map draws nothing around the globe, so the stars behind it show.
    return Stack(
      children: [
        const Positioned.fill(child: Starfield()),
        MapLibreMap(
          options: MapOptions(
            gestures: ShowcaseGestures.of(context),
            style: ExampleData.satellite,
            maxPitch: const .fixed(80),
            bearingLimit: const .free(),
            initCamera: widget.initCamera,
          ),
          onMapCreated: onMapCreated,
          onStyleLoaded: _onStyleLoaded,
          children: const [SourceAttribution()],
        ),
      ],
    );
  }

  void _onStyleLoaded(StyleController style) {
    // A globe, seen in vertical perspective, that turns into Mercator
    // between zoom levels 10 and 12.
    style
      ..setProjection(
        .interpolate(const .linear(), .zoom(), {
          10: const .literal(.verticalPerspective),
          12: const .literal(.mercator),
        }),
      )
      // A dim blue rim instead of a bright glow, for the night around it.
      ..sky.horizonColor = const .literal(Color(0xFF3D6FB8))
      ..sky.fogColor = const .literal(Color(0xFF1B3A6B))
      // The atmosphere around the globe fades out while zooming in.
      ..sky.atmosphereBlend = .interpolate(const .linear(), .zoom(), {
        0: const .literal(0.6),
        6: const .literal(0.6),
        9: const .literal(0),
      });
  }
}
