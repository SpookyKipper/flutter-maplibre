import 'package:http/http.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Draws a hiking path as a growing line.
@immutable
class LineGradientPage extends StatefulWidget {
  const LineGradientPage({super.key});

  @override
  State<LineGradientPage> createState() => _LineGradientPageState();
}

const _sourceId = 'AnimatedPath';
const _layerId = 'geojson-line';

/// The path is added once. The animation only moves the end of the line's
/// gradient along `line-progress`, a paint property, so the map neither
/// parses nor tiles the data again. An [AnimationController] updates it once
/// per frame.
class _LineGradientPageState extends State<LineGradientPage>
    with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 10),
  )..addListener(_onAnimate);
  LineStyleLayer? _line;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The path is added once. The animation only moves the end of the '
        "line's gradient along line-progress, a paint property, so the map "
        'neither parses nor tiles the data again.',
      ),
      options: [
        OptionButtons(
          children: [
            FilledButton.icon(
              onPressed: _line == null
                  ? null
                  : () => _animation.forward(from: 0),
              icon: const Icon(Icons.replay),
              label: const Text('Replay'),
            ),
          ],
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          // The bounds of the whole path, so that it fits once drawn.
          initCamera: CameraUpdate.bounds(
            GeoBox(
              west: -122.020158,
              east: -122.005147,
              south: 45.632416,
              north: 45.660109,
            ),
            margin: EdgeInsets.all(48),
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    _animation.stop();
    _line = null;
    final response = await get(
      Uri.parse('https://maplibre.org/maplibre-gl-js/docs/assets/hike.geojson'),
    );
    await style.sources.add(
      // line-progress needs the line metrics of the source.
      GeoJsonSource.data(
        id: _sourceId,
        data: .text(response.body),
        lineMetrics: true,
      ),
    );
    final line = LineStyleLayer(
      id: _layerId,
      sourceId: _sourceId,
      width: const .literal(5),
      cap: const .literal(LineCap.round),
      gradient: _gradient(0),
    );
    await style.layers.add(line);
    if (!mounted) return;
    setState(() => _line = line);
    _animation.forward(from: 0);
  }

  void _onAnimate() => _line?.gradient = _gradient(_animation.value);

  /// Colors the line up to [progress], from 0 at its start to 1 at its end,
  /// and hides the rest.
  static Expression<Color> _gradient(double progress) => .step(
    .lineProgress(),
    const .literal(Color(0xFF285DAA)),
    {progress: const .literal(Color(0x00000000))},
  );

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }
}
