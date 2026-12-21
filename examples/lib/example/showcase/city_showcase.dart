import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/expressions.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// Buildings extruded in 3D and colored by their height.
final cityShowcase = Showcase(
  id: '3d-city',
  title: '3D city',
  description:
      'OpenStreetMap buildings extruded in 3D, colored by their height with '
      'a data-driven expression, under a directional light.',
  scenes: _scenes,
  map: (scene, revision) => _CityMap(scene: scene, revision: revision),
);

const _scenes = [
  Scene(
    title: 'Lower Manhattan',
    caption:
        'The color of each building follows its render_height, from light '
        'blue for low ones to gold for skyscrapers.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -74.0112, lat: 40.7075),
      zoom: 15.4,
      bearing: -30,
      pitch: 60,
    ),
  ),
  Scene(
    title: 'Midtown',
    caption:
        'The light of the style shades the walls; ambient occlusion darkens '
        'them near the ground.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -73.9840, lat: 40.7560),
      zoom: 15.6,
      bearing: 30,
      pitch: 65,
    ),
    animation: CameraAnimation.ease(duration: Duration(seconds: 6)),
  ),
  Scene(
    title: 'London',
    caption:
        'The same expression styles every city: Tower Bridge and the Tower '
        'stay low and blue, while the Shard rises in gold across the river.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -0.0800, lat: 51.5050),
      zoom: 15.6,
      bearing: -60,
      pitch: 62,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 8)),
    hold: Duration(seconds: 14),
  ),
];

class _CityMap extends ShowcaseMap {
  const _CityMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_CityMap> createState() => _CityMapState();
}

class _CityMapState extends State<_CityMap> with SceneCamera {
  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
      options: MapOptions(
        gestures: ShowcaseGestures.of(context),
        style: ExampleData.liberty,
        maxPitch: const .fixed(80),
        bearingLimit: const .free(),
        initCamera: widget.initCamera,
      ),
      onMapCreated: onMapCreated,
      onStyleLoaded: _onStyleLoaded,
      children: const [SourceAttribution()],
    );
  }

  void _onStyleLoaded(StyleController style) {
    // The style already has the 3D buildings; the app only restyles them.
    style.layers.get<FillExtrusionStyleLayer>('building-3d')
      ?..color = ExampleExpressions.buildingColorByHeight
      ..opacity = const .literal(0.95)
      ..ambientOcclusionWallIntensity = const .literal(0.6)
      ..ambientOcclusionGroundIntensity = const .literal(0.4);
    style.light
      ..anchor = const .literal(.map)
      ..position = const .literal([1.4, 200, 35])
      ..intensity = const .literal(0.45);
  }
}
