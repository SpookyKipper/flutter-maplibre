import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:material_ui/material_ui.dart';

/// A Flutter widget, drawn once into an image, as the icon of a
/// [MarkerLayer].
@immutable
class WidgetIconPage extends StatefulWidget {
  const WidgetIconPage({super.key});

  @override
  State<WidgetIconPage> createState() => _WidgetIconPageState();
}

class _WidgetIconPageState extends State<WidgetIconPage> {
  /// Marinas of the French Riviera.
  final _points = <Feature<Point>>[
    const Feature(
      geometry: Point(Geographic(lon: 6.6386, lat: 43.2717)),
      properties: {'name': 'Saint-Tropez'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: 7.0123, lat: 43.5506)),
      properties: {'name': 'Cannes'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: 7.1278, lat: 43.5853)),
      properties: {'name': 'Port Vauban'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: 7.2858, lat: 43.6959)),
      properties: {'name': 'Nice'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: 7.4246, lat: 43.7347)),
      properties: {'name': 'Monaco'},
    ),
    const Feature(
      geometry: Point(Geographic(lon: 7.5206, lat: 43.7853)),
      properties: {'name': 'Menton'},
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'StyleController.addImageFromWidget draws the widget into a style '
        'image, which the marker layer uses as its icon. Unlike widgets of a '
        'WidgetLayer, thousands of such markers stay fast, but they are not '
        'interactive. Tap the map to add a marina.',
      ),
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            zoom: 8.6,
            center: Geographic(lon: 7.08, lat: 43.5),
          ),
        ),
        onStyleLoaded: (style) async {
          // The image has the card's logical size at icon size 1. Every style
          // that loads needs it again.
          await style.addImageFromWidget(
            id: 'card-marker',
            widget: const Card(
              color: Colors.white,
              child: Padding(
                padding: EdgeInsets.all(4),
                child: Icon(Icons.sailing, color: Color(0xFF285DAA), size: 36),
              ),
            ),
          );
        },
        onClick: (event) => setState(
          () => _points.add(
            Feature(
              geometry: Point(event.point),
              properties: {'name': 'Marina ${_points.length + 1}'},
            ),
          ),
        ),
        layers: [
          MarkerLayer(
            points: _points,
            textField: const .literal('{name}'),
            textFont: const .literal(ExampleData.font),
            textSize: const .literal(13),
            textHaloColor: const .literal(Colors.white),
            textHaloWidth: const .literal(1.5),
            textAllowOverlap: const .literal(true),
            iconAllowOverlap: const .literal(true),
            // The image that onStyleLoaded adds. The markers show it once it
            // is there.
            icon: const .named('card-marker'),
            iconAnchor: const .literal(IconAnchor.bottom),
            textOffset: const .literal(Offset(0, 0.8)),
          ),
        ],
        children: const [SourceAttribution()],
      ),
    );
  }
}
