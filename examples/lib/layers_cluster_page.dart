import 'dart:math';

import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

@immutable
class LayersClusterPage extends StatefulWidget {
  const LayersClusterPage({super.key});

  static const location = '/layers/cluster';

  @override
  State<LayersClusterPage> createState() => _LayersClusterPageState();
}

class _LayersClusterPageState extends State<LayersClusterPage> {
  /// 300 points scattered over central Europe, the same on every run.
  static final List<Geographic> _points = () {
    final random = Random(42);
    return [
      for (var i = 0; i < 300; i++)
        Geographic(
          lon: 6 + random.nextDouble() * 10,
          lat: 45 + random.nextDouble() * 7,
        ),
    ];
  }();

  var _widgets = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clusters'),
        actions: [
          const Text('Widgets'),
          Switch(
            value: _widgets,
            onChanged: (value) => setState(() => _widgets = value),
          ),
        ],
      ),
      body: MapLibreMap(
        options: const MapOptions(
          initCamera: CameraUpdate.position(
            zoom: 4,
            center: Geographic(lon: 11, lat: 48.5),
          ),
        ),
        layers: [
          if (!_widgets)
            MarkerLayer(
              points: [
                for (final point in _points) Feature(geometry: Point(point)),
              ],
              icon: const .iconData(Icons.location_on, color: Colors.red),
              iconAnchor: const .literal(IconAnchor.bottom),
              iconAllowOverlap: const .literal(true),
              // A tap on a cluster zooms in until it breaks up.
              cluster: LayerCluster(
                // Larger and darker with more points.
                circleRadius: Expression.step(
                  Expression.get('point_count').asNumber(),
                  const .literal(16),
                  {10: const .literal(20), 50: const .literal(26)},
                ),
                circleColor: Expression.step(
                  Expression.get('point_count').asNumber(),
                  const .literal(Colors.lightBlue),
                  {
                    10: const .literal(Colors.blue),
                    50: const .literal(Colors.indigo),
                  },
                ),
              ),
            ),
        ],
        children: [
          if (_widgets)
            WidgetLayer(
              markers: [
                for (final point in _points)
                  Marker(
                    point: point,
                    size: const Size.square(40),
                    alignment: Alignment.bottomCenter,
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.red,
                      size: 40,
                    ),
                  ),
              ],
              // A tap on a cluster shows its markers.
              cluster: WidgetLayerCluster(
                builder: (context, cluster) => CircleAvatar(
                  backgroundColor: Colors.indigo,
                  foregroundColor: Colors.white,
                  child: Text('${cluster.count}'),
                ),
              ),
            ),
          const SourceAttribution(),
        ],
      ),
    );
  }
}
