import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Draws satellite imagery on 3D terrain with [StyleController.setTerrain],
/// and shows the height of a tapped point with
/// [MapController.getTerrainElevation].
@immutable
class TerrainPage extends StatefulWidget {
  const TerrainPage({super.key});

  @override
  State<TerrainPage> createState() => _TerrainPageState();
}

const _demSourceId = 'terrain-dem';

class _TerrainPageState extends State<TerrainPage> {
  MapController? _controller;
  StyleController? _style;
  String? _elevation;
  var _terrain = true;
  var _exaggeration = 1.5;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A raster-dem source of Mapterhorn holds the heights. The terrain '
        'lifts every layer of the style onto them. Tap the map to read the '
        'elevation of a point.',
      ),
      options: [
        OptionSwitch(
          label: '3D terrain',
          value: _terrain,
          onChanged: (value) {
            setState(() => _terrain = value);
            _applyTerrain();
          },
        ),
        OptionSlider(
          label: 'Exaggeration',
          value: _exaggeration,
          min: 0.5,
          max: 3,
          divisions: 25,
          onChanged: _terrain
              ? (value) {
                  setState(() => _exaggeration = value);
                  _applyTerrain();
                }
              : null,
        ),
        OptionStatus(_elevation ?? 'Tap the map to read its elevation'),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.satellite,
          maxPitch: .fixed(85),
          bearingLimit: .free(),
          // Innsbruck and the Alps.
          initCamera: CameraUpdate.position(
            center: Geographic(lon: -119.57, lat: 37.73),
            zoom: 11,
            pitch: 75,
            bearing: -20,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onStyleLoaded: _onStyleLoaded,
        onClick: _onClick,
        children: const [MapScalebar(), SourceAttribution(), MapCompass()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain(_demSourceId));
    // A hazy sky over the Alps, with fog in the distance.
    style.sky
      ..skyColor = const .literal(Color(0xFF6FA8DC))
      ..horizonColor = const .literal(Color(0xFFE6EEF5))
      ..fogColor = const .literal(Color(0xFFE6EEF5))
      ..skyHorizonBlend = const .literal(0.6)
      ..horizonFogBlend = const .literal(0.5)
      ..fogGroundBlend = const .literal(0.7);
    _style = style;
    _applyTerrain();
  }

  void _onClick(MapEventClick event) {
    final meters = _controller?.getTerrainElevation(event.point);
    setState(
      () => _elevation = meters == null
          ? 'No terrain at the tapped point'
          // The map draws the heights exaggerated.
          : 'Elevation: ${(meters / _exaggeration).round()} m',
    );
  }

  void _applyTerrain() => _style?.setTerrain(
    _terrain
        ? StyleTerrain(sourceId: _demSourceId, exaggeration: _exaggeration)
        : null,
  );
}
