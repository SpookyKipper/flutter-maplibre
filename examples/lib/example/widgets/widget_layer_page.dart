import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Flutter widgets at coordinates on the map: upright, rotating with the
/// map or flat on the ground, and interactive.
@immutable
class WidgetLayerPage extends StatefulWidget {
  const WidgetLayerPage({super.key});

  @override
  State<WidgetLayerPage> createState() => _WidgetLayerPageState();
}

class _WidgetLayerPageState extends State<WidgetLayerPage> {
  final GlobalKey _mapKey = GlobalKey();
  MapController? _controller;
  StyleController? _style;
  var _globe = false;
  var _movements = const MapMovements();
  String _status = 'Tap, long press or drag the red markers.';

  /// The positions of the interactive markers.
  final _positions = [
    const Geographic(lon: -8, lat: -12),
    const Geographic(lon: 0, lat: -12),
    const Geographic(lon: 8, lat: -12),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A WidgetLayer places widgets at coordinates. rotate turns them '
        'with the map, flat lays them on the ground. With allowInteraction '
        'they receive gestures. Long press the map to add a marker.',
      ),
      options: [
        OptionSwitch(
          label: 'Globe',
          value: _globe,
          onChanged: (value) {
            setState(() => _globe = value);
            _applyProjection();
          },
        ),
        OptionStatus(_status),
      ],
      body: MapLibreMap(
        key: _mapKey,
        options: MapOptions(
          style: ExampleData.positron,
          movements: _movements,
          bearingLimit: const .free(),
          maxPitch: const .fixed(70),
          initCamera: const CameraUpdate.position(
            zoom: 3.2,
            center: Geographic(lon: 0, lat: -5),
            pitch: 30,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onStyleLoaded: (style) {
          _style = style;
          _applyProjection();
        },
        onLongClick: (event) => setState(() {
          _positions.add(event.point);
          _status = 'Added marker ${_positions.length}.';
        }),
        children: [
          const WidgetLayer(
            markers: [
              Marker(
                size: Size(110, 70),
                point: Geographic(lon: -12, lat: 2),
                alignment: Alignment.bottomCenter,
                child: _Pin(label: 'Upright', color: Color(0xFF285DAA)),
              ),
              Marker(
                size: Size(110, 70),
                point: Geographic(lon: -4, lat: 2),
                alignment: Alignment.bottomCenter,
                rotate: true,
                child: _Pin(label: 'Rotates', color: Color(0xFF285DAA)),
              ),
              Marker(
                size: Size(110, 70),
                point: Geographic(lon: 4, lat: 2),
                alignment: Alignment.bottomCenter,
                flat: true,
                child: _Pin(label: 'Flat', color: Color(0xFF285DAA)),
              ),
              Marker(
                size: Size(110, 70),
                point: Geographic(lon: 12, lat: 2),
                alignment: Alignment.bottomCenter,
                flat: true,
                rotate: true,
                child: _Pin(label: 'Flat, rotates', color: Color(0xFF285DAA)),
              ),
            ],
          ),
          WidgetLayer(
            allowInteraction: true,
            markers: [
              for (final (i, position) in _positions.indexed)
                Marker(
                  size: const Size(110, 70),
                  point: position,
                  alignment: Alignment.bottomCenter,
                  child: GestureDetector(
                    onTap: () =>
                        setState(() => _status = 'Tapped marker ${i + 1}.'),
                    onLongPress: () => setState(() {
                      _positions.removeAt(i);
                      _status = 'Removed marker ${i + 1}.';
                    }),
                    // Panning stops while a marker is dragged.
                    onPanStart: (_) => setState(
                      () => _movements = const MapMovements(pan: false),
                    ),
                    onPanUpdate: (details) =>
                        _moveTo(i, details.globalPosition),
                    onPanEnd: (_) => setState(() {
                      _movements = const MapMovements();
                      _status = 'Moved marker ${i + 1}.';
                    }),
                    child: const _Pin(
                      label: 'Drag me',
                      color: Color(0xFFD32F2F),
                    ),
                  ),
                ),
            ],
          ),
          // The controls above the widget markers.
          const SourceAttribution(),
          const MapCompass(),
        ],
      ),
    );
  }

  /// Moves marker [index] to the global position of the pointer.
  void _moveTo(int index, Offset global) {
    final box = _mapKey.currentContext?.findRenderObject() as RenderBox?;
    final controller = _controller;
    if (box == null || controller == null) return;
    setState(
      () => _positions[index] = controller.toLngLat(box.globalToLocal(global)),
    );
  }

  void _applyProjection() => _style?.setProjection(
    .literal(_globe ? MapProjection.globe : MapProjection.mercator),
  );
}

/// A pin with a label above it.
class _Pin extends StatelessWidget {
  const _Pin({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      HintLabel(label),
      Icon(Icons.location_on, color: color, size: 44),
    ],
  );
}
