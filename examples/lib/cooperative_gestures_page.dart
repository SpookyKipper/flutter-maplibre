import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class CooperativeGesturesPage extends StatelessWidget {
  const CooperativeGesturesPage({super.key});

  static const location = '/cooperative-gestures';

  @override
  Widget build(BuildContext context) {
    const paragraph = Padding(
      padding: EdgeInsets.all(16),
      child: Text(
        'Scroll the page with one finger or the scroll wheel, also over the '
        'map. Two fingers, or Ctrl or Cmd with the scroll wheel, move the '
        'map.',
        style: TextStyle(fontSize: 18),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Cooperative Gestures')),
      body: ListView(
        children: [
          for (var i = 0; i < 4; i++) paragraph,
          const SizedBox(
            height: 400,
            child: MapLibreMap(
              options: MapOptions(
                initCamera: CameraUpdate.position(
                  center: Geographic(lon: 9.17, lat: 47.68),
                  zoom: 5,
                ),
                gestures: MapGestures.cooperative(),
              ),
            ),
          ),
          for (var i = 0; i < 8; i++) paragraph,
        ],
      ),
    );
  }
}
