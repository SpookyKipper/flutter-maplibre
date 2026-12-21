import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Two maps side by side, the second following the camera of the first.
@immutable
class TwoMapsPage extends StatefulWidget {
  const TwoMapsPage({super.key});

  @override
  State<TwoMapsPage> createState() => _TwoMapsPageState();
}

class _TwoMapsPageState extends State<TwoMapsPage> {
  static const _start = CameraPosition(
    center: Geographic(lon: 16.37, lat: 48.21),
    zoom: 12,
    bearing: 0,
    pitch: 0,
  );

  var _sync = true;
  CameraPosition _camera = _start;

  @override
  Widget build(BuildContext context) {
    const style = MapOptions(
      style: ExampleData.liberty,
      initCamera: CameraUpdate.position(
        center: Geographic(lon: 16.37, lat: 48.21),
        zoom: 12,
      ),
    );
    const satellite = MapOptions(
      style: ExampleData.satellite,
      initCamera: CameraUpdate.position(
        center: Geographic(lon: 16.37, lat: 48.21),
        zoom: 12,
      ),
    );
    return ExampleScaffold(
      info: const Text(
        'Each map has its own controller, style and renderer. With the '
        'cameras synced, the second map is a MapLibreMap.withCamera that '
        'shows the camera that the first one reports in onCameraMove.',
      ),
      options: [
        OptionSwitch(
          label: 'Sync the cameras',
          value: _sync,
          onChanged: (value) => setState(() => _sync = value),
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final first = MapLibreMap(
            options: style,
            onCameraMove: (event) => setState(() => _camera = event.camera),
            children: const [SourceAttribution()],
          );
          final second = _sync
              ? MapLibreMap.withCamera(
                  camera: _camera,
                  options: satellite,
                  children: const [SourceAttribution()],
                )
              : const MapLibreMap(
                  options: satellite,
                  children: [SourceAttribution()],
                );
          final children = [
            Expanded(child: first),
            const SizedBox.square(dimension: 2),
            Expanded(child: second),
          ];
          return constraints.maxWidth > constraints.maxHeight
              ? Row(children: children)
              : Column(children: children);
        },
      ),
    );
  }
}
