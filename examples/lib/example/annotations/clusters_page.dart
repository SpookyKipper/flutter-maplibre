import 'dart:math';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Clusters of a marker layer and of a widget layer.
@immutable
class ClustersPage extends StatefulWidget {
  const ClustersPage({super.key});

  @override
  State<ClustersPage> createState() => _ClustersPageState();
}

class _ClustersPageState extends State<ClustersPage> {
  /// 300 points scattered over the Iberian Peninsula, the same on every
  /// run.
  static final List<Geographic> _points = () {
    final random = Random(42);
    return [
      for (var i = 0; i < 300; i++)
        Geographic(
          lon: -8.5 + random.nextDouble() * 11,
          lat: 37 + random.nextDouble() * 6,
        ),
    ];
  }();

  var _widgets = false;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Nearby points of a marker, circle or widget layer merge into '
        'clusters. A tap on a cluster of the marker layer zooms in until it '
        'breaks up; a tap on a widget cluster shows its markers.',
      ),
      options: [
        OptionChoice<bool>(
          label: 'Layer',
          values: const {false: 'Marker layer', true: 'Widget layer'},
          selected: _widgets,
          onChanged: (value) => setState(() => _widgets = value),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 5,
            center: Geographic(lon: -3.5, lat: 40),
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
