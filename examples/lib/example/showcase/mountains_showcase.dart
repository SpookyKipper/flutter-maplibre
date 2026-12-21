import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// Satellite imagery on 3D terrain, with 3D buildings on top of it.
final mountainsShowcase = Showcase(
  id: 'mountains',
  title: 'Mountains in 3D',
  description:
      'Satellite imagery on 3D terrain under a hazy sky, with OpenStreetMap '
      'buildings extruded on the slopes.',
  scenes: _scenes,
  map: (scene, revision) => _MountainsMap(scene: scene, revision: revision),
);

const _scenes = [
  Scene(
    title: 'The Matterhorn',
    caption:
        'Heights of a raster-dem source lift the satellite imagery into 3D '
        'terrain.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 7.6586, lat: 45.9763),
      zoom: 12.6,
      bearing: -125,
      pitch: 72,
    ),
  ),
  Scene(
    title: 'Zermatt',
    caption:
        'Buildings of a vector source stand on the terrain as 3D '
        'extrusions, each at its own height.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 7.7475, lat: 46.0215),
      zoom: 13.2,
      bearing: 205,
      pitch: 62,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 6)),
  ),
  Scene(
    title: 'Innsbruck',
    caption:
        'A city in the valley, the Nordkette right behind it: terrain and '
        'buildings in one view.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 11.3933, lat: 47.2700),
      zoom: 13.4,
      bearing: 15,
      pitch: 72,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 7)),
  ),
];

class _MountainsMap extends ShowcaseMap {
  const _MountainsMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_MountainsMap> createState() => _MountainsMapState();
}

class _MountainsMapState extends State<_MountainsMap> with SceneCamera {
  @override
  Widget build(BuildContext context) {
    return MapLibreMap(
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
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain());
    style
      ..setTerrain(
        const StyleTerrain(sourceId: ExampleData.terrainId, exaggeration: 1.2),
      )
      ..sky.skyColor = const .literal(Color(0xFF5E93D1))
      ..sky.horizonColor = const .literal(Color(0xFFE3ECF6))
      ..sky.fogColor = const .literal(Color(0xFFE3ECF6))
      ..sky.skyHorizonBlend = const .literal(0.6)
      ..sky.horizonFogBlend = const .literal(0.5)
      ..sky.fogGroundBlend = const .literal(0.6);
    await style.sources.add(
      const VectorSource.url(id: 'openmaptiles', url: ExampleData.openMapTiles),
    );
    await style.layers.add(
      FillExtrusionStyleLayer(
        id: 'buildings',
        sourceId: 'openmaptiles',
        sourceLayerId: 'building',
        minZoom: 13,
        color: const .literal(Color(0xFFF7F1E8)),
        height: .coalesce([
          .get('render_height').asNumber(),
          const .literal(6),
        ]),
        base: .coalesce([
          .get('render_min_height').asNumber(),
          const .literal(0),
        ]),
        opacity: const .literal(0.9),
      ),
    );
  }
}
