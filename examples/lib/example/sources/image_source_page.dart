import 'dart:async';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Georeferenced images: an animated weather radar loop from URLs and an
/// image of the app's assets.
@immutable
class ImageSourcePage extends StatefulWidget {
  const ImageSourcePage({super.key});

  @override
  State<ImageSourcePage> createState() => _ImageSourcePageState();
}

/// The four corners of the radar images.
const _radarCorners = LngLatQuad(
  topLeft: Geographic(lon: -80.425, lat: 46.437),
  topRight: Geographic(lon: -71.516, lat: 46.437),
  bottomRight: Geographic(lon: -71.516, lat: 37.936),
  bottomLeft: Geographic(lon: -80.425, lat: 37.936),
);

/// The frames of the radar loop.
String _radarFrame(int index) =>
    'https://maplibre.org/maplibre-gl-js/docs/assets/radar$index.gif';

class _ImageSourcePageState extends State<ImageSourcePage> {
  StyleController? _style;
  final _radarLayers = <RasterStyleLayer>[];
  Timer? _timer;
  var _frame = 0;
  var _playing = true;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'An image source places an image between four coordinates. The radar '
        'loop shows one of five image layers at a time. Flutter decodes the '
        'GIF frames of an ImageProvider; the marker comes from '
        'an ImageProvider of the assets.',
      ),
      options: [
        OptionSwitch(
          label: 'Play the radar loop',
          value: _playing,
          onChanged: (value) {
            setState(() => _playing = value);
            _restartTimer();
          },
        ),
        OptionStatus('Frame ${_frame + 1} of 5'),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.dark,
          initCamera: CameraUpdate.position(
            zoom: 5,
            center: Geographic(lon: -79, lat: 41.5),
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    // One source and layer per frame. The loop shows one layer at a time.
    _radarLayers.clear();
    for (var index = 0; index < 5; index++) {
      await style.sources.add(
        // Flutter decodes the GIF frames.
        ImageSource.provider(
          id: 'radar-$index',
          image: NetworkImage(_radarFrame(index)),
          coordinates: _radarCorners,
        ),
      );
      final layer = RasterStyleLayer(
        id: 'radar-$index',
        sourceId: 'radar-$index',
        visible: index == _frame,
        opacity: const .literal(0.8),
        fadeDuration: const .literal(0),
      );
      await style.layers.add(layer);
      _radarLayers.add(layer);
    }

    // An image from a Flutter ImageProvider, here an asset. FileImage,
    // NetworkImage and MemoryImage work the same way, and ImageSource.bytes
    // takes the encoded image directly.
    await style.sources.add(
      const ImageSource.provider(
        id: 'asset',
        image: AssetImage('assets/images/marker.png'),
        coordinates: LngLatQuad(
          topLeft: Geographic(lon: -84.5, lat: 41.5),
          topRight: Geographic(lon: -83, lat: 41.5),
          bottomRight: Geographic(lon: -83, lat: 40.4),
          bottomLeft: Geographic(lon: -84.5, lat: 40.4),
        ),
      ),
    );
    await style.layers.add(RasterStyleLayer(id: 'asset', sourceId: 'asset'));
    if (!mounted) return;
    // Set last, so that the loop starts only once every frame has its layer.
    _style = style;
    _restartTimer();
  }

  void _restartTimer() {
    _timer?.cancel();
    if (!_playing || _style == null || _radarLayers.length < 5) return;
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      _radarLayers[_frame].visible = false;
      setState(() => _frame = (_frame + 1) % 5);
      _radarLayers[_frame].visible = true;
    });
  }
}
