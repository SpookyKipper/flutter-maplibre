import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Moves the camera in every way the [MapController] offers, and shows
/// where it is.
@immutable
class CameraPage extends StatefulWidget {
  const CameraPage({super.key});

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> {
  MapController? _controller;
  CameraPosition? _camera;
  var _fieldOfView = 36.87;
  String? _result;

  /// The label of the button whose animation runs.
  String? _running;

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return ExampleScaffold(
      info: const Text(
        'moveCamera jumps, animateCamera eases or flies. Bounds, points and '
        'geometries fit into the map with a margin. lookAt places the camera '
        'at a point in the air.',
      ),
      options: [
        const OptionHeading('Move'),
        OutlinedButton(
          onPressed: () => _controller?.moveCamera(
            const CameraUpdate.position(
              center: Geographic(lon: 172.4714, lat: -42.4862),
              zoom: 4,
              pitch: 0,
              bearing: 0,
            ),
          ),
          child: const Text('Jump to New Zealand'),
        ),
        _animationButton(
          'Ease to Iceland',
          () => _animate(
            const CameraUpdate.position(
              center: Geographic(lon: -18.6874, lat: 64.9445),
              zoom: 5,
              bearing: -50,
              pitch: 60,
            ),
            const CameraAnimation.ease(duration: Duration(seconds: 3)),
          ),
        ),
        _animationButton(
          'Fly to Rome',
          () => _animate(
            const CameraUpdate.position(
              center: Geographic(lon: 12.4922, lat: 41.8902),
              zoom: 15.5,
              bearing: 30,
              pitch: 55,
            ),
            const CameraAnimation.fly(),
          ),
        ),
        _animationButton(
          'Fit Switzerland',
          () => _animate(
            const CameraUpdate.bounds(
              GeoBox(
                west: 5.894357,
                east: 10.560848,
                south: 45.806154,
                north: 47.902069,
              ),
              margin: EdgeInsets.all(40),
              // Fit the bounds seen from straight above, whatever the
              // camera looks like now.
              bearing: 0,
              pitch: 0,
            ),
            const CameraAnimation.fly(),
          ),
        ),
        _animationButton('Orbit around the center', _orbit),
        _animationButton(
          'Look at Mount Fuji',
          () => _animate(
            // From a plane 10 km up, south east of Mount Fuji.
            const CameraUpdate.lookAt(
              Geographic(lon: 138.7274, lat: 35.3606, elev: 3776),
              from: Geographic(lon: 138.85, lat: 35.25, elev: 10000),
            ),
            const CameraAnimation.fly(),
          ),
        ),
        OptionSlider(
          label: 'Field of view',
          value: _fieldOfView,
          min: 10,
          max: 90,
          format: (value) => '${value.round()}°',
          onChanged: (value) {
            setState(() => _fieldOfView = value);
            _controller?.moveCamera(CameraUpdate.position(fieldOfView: value));
          },
        ),
        const OptionHeading('Read'),
        OptionButtons(
          children: [
            OutlinedButton(
              onPressed: () {
                final bounds = _controller?.getVisibleBounds();
                if (bounds == null) return;
                setState(
                  () => _result =
                      'Visible bounds: west ${bounds.west.toStringAsFixed(2)}, '
                      'south ${bounds.south.toStringAsFixed(2)}, '
                      'east ${bounds.east.toStringAsFixed(2)}, '
                      'north ${bounds.north.toStringAsFixed(2)}',
                );
              },
              child: const Text('Visible bounds'),
            ),
            OutlinedButton(
              onPressed: () {
                final region = _controller?.getVisibleRegion();
                if (region == null) return;
                String format(Geographic corner) =>
                    '${corner.lat.toStringAsFixed(2)}, '
                    '${corner.lon.toStringAsFixed(2)}';
                setState(
                  () => _result =
                      'Visible region: far ${format(region.farLeft)} to '
                      '${format(region.farRight)}, near '
                      '${format(region.nearLeft)} to ${format(region.nearRight)}',
                );
              },
              child: const Text('Visible region'),
            ),
            OutlinedButton(
              onPressed: () {
                final controller = _controller;
                if (controller == null) return;
                final lat = controller.getCamera().center.lat;
                final meters = controller.getMetersPerPixelAtLatitude(lat);
                setState(
                  () => _result =
                      '${meters.toStringAsFixed(2)} m per pixel at the center',
                );
              },
              child: const Text('Meters per pixel'),
            ),
          ],
        ),
        if (camera != null)
          OptionStatus(
            'Center ${camera.center.lat.toStringAsFixed(4)}, '
            '${camera.center.lon.toStringAsFixed(4)}\n'
            'Zoom ${camera.zoom.toStringAsFixed(2)}, '
            'bearing ${camera.bearing.toStringAsFixed(1)}°, '
            'pitch ${camera.pitch.toStringAsFixed(1)}°'
            '${_result == null ? '' : '\n\n$_result'}',
          ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          maxPitch: .fixed(85),
          bearingLimit: .free(),
          // lookAt places the camera above the ground.
          centerClampedToGround: false,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: -20, lat: 40),
            zoom: 2.5,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onCameraMove: (event) => setState(() => _camera = event.camera),
        onCameraMoveEnd: (event) => setState(() => _camera = event.camera),
        children: const [
          MapScalebar(),
          SourceAttribution(),
          MapControlButtons(),
          MapCompass(),
        ],
      ),
    );
  }

  /// A button that starts an animation, and while it runs, a button next
  /// to it that stops it.
  Widget _animationButton(String label, Future<void> Function() animate) {
    final running = _running == label;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                setState(() => _running = label);
                await animate();
                if (mounted && _running == label) {
                  setState(() => _running = null);
                }
              },
              child: Text(label),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 150),
            child: running
                ? Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: IconButton.filled(
                      tooltip: 'Stop',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFD32F2F),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.stop),
                      onPressed: () => _controller?.stopCamera(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Future<void> _animate(CameraUpdate update, CameraAnimation animation) async {
    final result = await _controller?.animateCamera(
      update,
      animation: animation,
    );
    if (result != null && mounted) {
      setState(() => _result = 'Animation ${result.name}');
    }
  }

  /// Turns the camera once around the center of the map.
  Future<void> _orbit() async {
    final controller = _controller;
    if (controller == null) return;
    final camera = controller.getCamera();
    for (final step in [120, 240, 360]) {
      final result = await controller.animateCamera(
        CameraUpdate.position(
          bearing: camera.bearing + step,
          pitch: camera.pitch < 45 ? 55 : camera.pitch,
        ),
        animation: const CameraAnimation.ease(
          duration: Duration(seconds: 4),
          curve: Cubic(0, 0, 1, 1),
        ),
      );
      if (result != CameraAnimationResult.completed || !mounted) return;
    }
  }
}
