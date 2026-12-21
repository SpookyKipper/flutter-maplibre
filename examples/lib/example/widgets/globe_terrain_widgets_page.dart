import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Widget markers on a globe and on 3D terrain.
@immutable
class GlobeTerrainWidgetsPage extends StatefulWidget {
  const GlobeTerrainWidgetsPage({super.key});

  @override
  State<GlobeTerrainWidgetsPage> createState() =>
      _GlobeTerrainWidgetsPageState();
}

enum _View { globe, terrain }

const _cities = [
  ('Tokyo', Geographic(lon: 139.69, lat: 35.69)),
  ('Sydney', Geographic(lon: 151.21, lat: -33.87)),
  ('Cape Town', Geographic(lon: 18.42, lat: -33.92)),
  ('Rio de Janeiro', Geographic(lon: -43.2, lat: -22.91)),
  ('New York', Geographic(lon: -74.01, lat: 40.71)),
  ('Reykjavík', Geographic(lon: -21.94, lat: 64.15)),
  ('Nairobi', Geographic(lon: 36.82, lat: -1.29)),
  ('Mumbai', Geographic(lon: 72.88, lat: 19.08)),
  ('Lima', Geographic(lon: -77.04, lat: -12.05)),
  ('Anchorage', Geographic(lon: -149.9, lat: 61.22)),
];

const _peaks = [
  ('Zugspitze', Geographic(lon: 10.9863, lat: 47.4211)),
  ('Alpspitze', Geographic(lon: 11.0461, lat: 47.4123)),
  ('Hochwanner', Geographic(lon: 11.0897, lat: 47.3956)),
  ('Schneefernerkopf', Geographic(lon: 10.9689, lat: 47.4086)),
];

class _GlobeTerrainWidgetsPageState extends State<GlobeTerrainWidgetsPage> {
  MapController? _controller;
  StyleController? _style;
  _View _view = .globe;
  var _flat = false;

  @override
  Widget build(BuildContext context) {
    final places = _view == _View.globe ? _cities : _peaks;
    return ExampleScaffold(
      info: const Text(
        'Widgets of a WidgetLayer follow the globe and stand on the terrain. '
        'On the far side of the globe they leave the widget tree. Flat '
        'markers lie on the ground and curve away with the globe.',
      ),
      options: [
        OptionChoice<_View>(
          label: 'View',
          values: const {_View.globe: 'Globe', _View.terrain: '3D terrain'},
          selected: _view,
          onChanged: _setView,
        ),
        OptionSwitch(
          label: 'Flat markers',
          value: _flat,
          onChanged: (value) => setState(() => _flat = value),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.satellite,
          maxPitch: .fixed(80),
          bearingLimit: .free(),
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 20, lat: 20),
            zoom: 1.5,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onStyleLoaded: (style) async {
          _style = style;
          await style.sources.add(ExampleData.terrain());
          style.setProjection(const .literal(.globe));
          _applyView();
        },
        children: [
          WidgetLayer(
            markers: [
              for (final (name, point) in places)
                Marker(
                  point: point,
                  size: const Size(140, 52),
                  alignment: Alignment.bottomCenter,
                  flat: _flat,
                  child: _Label(name),
                ),
            ],
          ),
          const SourceAttribution(),
        ],
      ),
    );
  }

  void _setView(_View view) {
    setState(() => _view = view);
    _applyView();
    _controller?.animateCamera(switch (view) {
      _View.globe => const .position(
        center: Geographic(lon: 20, lat: 20),
        zoom: 1.5,
        pitch: 0,
        bearing: 0,
      ),
      _View.terrain => const .position(
        center: Geographic(lon: 11, lat: 47.44),
        zoom: 12.3,
        pitch: 70,
        bearing: 200,
      ),
    }, animation: const .fly(duration: Duration(seconds: 4)));
  }

  void _applyView() => _style?.setTerrain(
    _view == _View.terrain
        ? const StyleTerrain(sourceId: 'terrain', exaggeration: 1.2)
        : null,
  );
}

/// A name above a pin.
class _Label extends StatelessWidget {
  const _Label(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(
          color: Brand.darkBackground.withValues(alpha: 0.85),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Brand.lightBlue),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            name,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ),
      ),
      Container(width: 2, height: 14, color: Brand.lightBlue),
      Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: Brand.lightBlue,
          shape: BoxShape.circle,
        ),
      ),
    ],
  );
}
