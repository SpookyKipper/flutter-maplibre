import 'dart:async';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Pauses the rendering of hidden maps, and of a map on request.
@immutable
class PausedRenderingPage extends StatefulWidget {
  const PausedRenderingPage({super.key});

  @override
  State<PausedRenderingPage> createState() => _PausedRenderingPageState();
}

/// Two maps in the tabs of an [IndexedStack]. The hidden map pauses on its
/// own and keeps its camera and tiles, and the shown one can be paused with
/// [MapLibreMap.paused].
class _PausedRenderingPageState extends State<PausedRenderingPage> {
  static const List<({String label, Geographic center})> _maps = [
    (label: 'Barcelona', center: Geographic(lon: 2.17, lat: 41.39)),
    (label: 'Buenos Aires', center: Geographic(lon: -58.38, lat: -34.6)),
  ];

  var _index = 0;

  /// Whether each map stopped rendering, as its events report.
  final List<bool> _paused = List.filled(_maps.length, false);

  /// Whether each map is paused with [MapLibreMap.paused].
  final List<bool> _pausedByFlag = List.filled(_maps.length, false);

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Both maps stay mounted in an IndexedStack. The one that is not shown '
        'pauses on its own: it stops rendering but keeps its style, camera '
        'and tiles, and shows the latest camera once you return. '
        'MapLibreMap.paused pauses the shown map, for cases Flutter does not '
        'report, such as kept-alive TabBarView pages. On web, maps render '
        'only when they change and never pause.',
      ),
      options: [
        OptionChoice<int>(
          label: 'Shown map',
          values: {for (final (i, map) in _maps.indexed) i: map.label},
          selected: _index,
          onChanged: (index) => setState(() => _index = index),
        ),
        OptionSwitch(
          label: 'Pause the shown map',
          value: _pausedByFlag[_index],
          onChanged: (value) => setState(() => _pausedByFlag[_index] = value),
        ),
        for (final (i, map) in _maps.indexed)
          OptionStatus('${map.label}: ${_paused[i] ? 'paused' : 'rendering'}'),
      ],
      body: IndexedStack(
        index: _index,
        children: [
          for (final (i, map) in _maps.indexed)
            _RotatingMap(
              center: map.center,
              paused: _pausedByFlag[i],
              rendering: !_paused[i],
              onRenderingChanged: (paused) =>
                  setState(() => _paused[i] = paused),
            ),
        ],
      ),
    );
  }
}

/// A map whose camera turns all the time, so that it renders every frame
/// while it is not paused.
class _RotatingMap extends StatefulWidget {
  const _RotatingMap({
    required this.center,
    required this.paused,
    required this.rendering,
    required this.onRenderingChanged,
  });

  final Geographic center;
  final bool paused;
  final bool rendering;
  final ValueChanged<bool> onRenderingChanged;

  @override
  State<_RotatingMap> createState() => _RotatingMapState();
}

class _RotatingMapState extends State<_RotatingMap> {
  MapController? _controller;
  Timer? _timer;
  var _bearing = 0.0;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _onMapCreated(MapController controller) {
    _controller = controller;
    // The camera keeps turning while the map is paused. It shows the latest
    // bearing once it renders again.
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      _bearing = (_bearing + 1) % 360;
      unawaited(
        _controller?.moveCamera(CameraUpdate.position(bearing: _bearing)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        MapLibreMap(
          options: MapOptions(
            style: ExampleData.liberty,
            initCamera: CameraUpdate.position(center: widget.center, zoom: 11),
          ),
          paused: widget.paused,
          onMapCreated: _onMapCreated,
          onRenderingChanged: (event) =>
              widget.onRenderingChanged(event.paused),
        ),
        if (!widget.rendering)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.black26,
              child: Center(
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Rendering paused',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
