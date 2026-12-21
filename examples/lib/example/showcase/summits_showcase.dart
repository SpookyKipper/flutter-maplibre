import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// Flutter widgets as labels of summits on 3D terrain.
final summitsShowcase = Showcase(
  id: 'summits',
  title: 'Summits',
  description:
      'Flutter widgets label the highest peaks of the Alps on 3D terrain. '
      'Tap the map to read the elevation there.',
  scenes: _scenes,
  map: (scene, revision) => _SummitsMap(scene: scene, revision: revision),
);

const _scenes = [
  Scene(
    title: 'Bernese Oberland',
    caption:
        'Each label is a widget of a WidgetLayer, standing on the terrain at '
        'its peak.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 8.03, lat: 46.57),
      zoom: 11.2,
      bearing: 160,
      pitch: 72,
    ),
  ),
  Scene(
    title: 'Mont Blanc',
    caption:
        'The labels move with the camera and the terrain, and hide when '
        'they leave the map.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 6.92, lat: 45.87),
      zoom: 11.4,
      bearing: -150,
      pitch: 72,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 7)),
  ),
  Scene(
    title: 'The Dolomites',
    caption:
        'Tap anywhere: getTerrainElevation reads the height of the terrain '
        'under the finger.',
    camera: CameraUpdate.position(
      center: Geographic(lon: 12.27, lat: 46.585),
      zoom: 11.6,
      bearing: 20,
      pitch: 72,
    ),
    animation: CameraAnimation.fly(duration: Duration(seconds: 7)),
  ),
];

/// A peak and its height in meters.
typedef _Peak = ({String name, Geographic point, int height});

const List<_Peak> _peaks = [
  (name: 'Eiger', point: Geographic(lon: 8.0053, lat: 46.5776), height: 3967),
  (name: 'Mönch', point: Geographic(lon: 7.9974, lat: 46.5585), height: 4107),
  (
    name: 'Jungfrau',
    point: Geographic(lon: 7.9626, lat: 46.5368),
    height: 4158,
  ),
  (
    name: 'Finsteraarhorn',
    point: Geographic(lon: 8.1262, lat: 46.5372),
    height: 4274,
  ),
  (
    name: 'Schreckhorn',
    point: Geographic(lon: 8.1181, lat: 46.5900),
    height: 4078,
  ),
  (
    name: 'Aletschhorn',
    point: Geographic(lon: 7.9930, lat: 46.4650),
    height: 4193,
  ),
  (
    name: 'Mont Blanc',
    point: Geographic(lon: 6.8652, lat: 45.8326),
    height: 4806,
  ),
  (
    name: 'Aiguille Verte',
    point: Geographic(lon: 6.9706, lat: 45.9347),
    height: 4122,
  ),
  (
    name: 'Grandes Jorasses',
    point: Geographic(lon: 6.9881, lat: 45.8689),
    height: 4208,
  ),
  (
    name: 'Aiguille du Midi',
    point: Geographic(lon: 6.8874, lat: 45.8786),
    height: 3842,
  ),
  (
    name: 'Tre Cime di Lavaredo',
    point: Geographic(lon: 12.3047, lat: 46.6187),
    height: 2999,
  ),
  (
    name: 'Monte Cristallo',
    point: Geographic(lon: 12.1983, lat: 46.5800),
    height: 3221,
  ),
  (
    name: 'Sorapiss',
    point: Geographic(lon: 12.2183, lat: 46.5153),
    height: 3205,
  ),
  (
    name: 'Cima Dodici',
    point: Geographic(lon: 12.3554, lat: 46.6258),
    height: 3094,
  ),
  (
    name: 'Monte Cristallino',
    point: Geographic(lon: 12.2050, lat: 46.6000),
    height: 2775,
  ),
];

class _SummitsMap extends ShowcaseMap {
  const _SummitsMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_SummitsMap> createState() => _SummitsMapState();
}

class _SummitsMapState extends State<_SummitsMap> with SceneCamera {
  static const _exaggeration = 1.2;

  /// The elevation of the last tap.
  ({Geographic point, double meters})? _tap;

  @override
  Widget build(BuildContext context) {
    final tap = _tap;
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
      onClick: _onClick,
      children: [
        WidgetLayer(
          markers: [
            for (final peak in _peaks)
              Marker(
                point: peak.point,
                size: const Size(240, 52),
                alignment: Alignment.bottomCenter,
                child: _PeakLabel(
                  title: peak.name,
                  subtitle: '${peak.height} m',
                ),
              ),
            if (tap != null)
              Marker(
                point: tap.point,
                size: const Size(240, 52),
                alignment: Alignment.bottomCenter,
                child: _PeakLabel(
                  title: 'You tapped',
                  subtitle: '${tap.meters.round()} m',
                  highlight: true,
                ),
              ),
          ],
        ),
        const SourceAttribution(),
      ],
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain());
    style
      ..setTerrain(
        const StyleTerrain(
          sourceId: ExampleData.terrainId,
          exaggeration: _exaggeration,
        ),
      )
      ..sky.skyColor = const .literal(Color(0xFF5E93D1))
      ..sky.horizonColor = const .literal(Color(0xFFE3ECF6))
      ..sky.fogColor = const .literal(Color(0xFFE3ECF6))
      ..sky.skyHorizonBlend = const .literal(0.6)
      ..sky.horizonFogBlend = const .literal(0.5)
      ..sky.fogGroundBlend = const .literal(0.6);
  }

  void _onClick(MapEventClick event) {
    final meters = controller?.getTerrainElevation(event.point);
    setState(
      () => _tap = meters == null
          ? null
          // The map draws the heights exaggerated.
          : (point: event.point, meters: meters / _exaggeration),
    );
  }
}

/// A label above a short pin that points at its place.
class _PeakLabel extends StatelessWidget {
  const _PeakLabel({
    required this.title,
    required this.subtitle,
    this.highlight = false,
  });

  final String title;
  final String subtitle;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final color = highlight ? const Color(0xFFF2B33D) : Colors.white;
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xD9111725),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color, width: highlight ? 1.5 : 0.5),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$title ',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(
                    text: subtitle,
                    style: const TextStyle(color: Color(0xFF95BEFA)),
                  ),
                ],
              ),
              style: TextStyle(color: color, fontSize: 12),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        Container(width: 1.5, height: 18, color: color),
      ],
    );
  }
}
