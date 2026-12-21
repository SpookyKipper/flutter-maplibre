import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Lists the features of the style under a tap, and centers the map on a
/// tapped point feature.
@immutable
class QueryFeaturesPage extends StatefulWidget {
  const QueryFeaturesPage({super.key});

  @override
  State<QueryFeaturesPage> createState() => _QueryFeaturesPageState();
}

class _QueryFeaturesPageState extends State<QueryFeaturesPage> {
  MapController? _controller;
  List<RenderedFeature>? _features;
  var _radius = 0.0;
  var _centerOnPoints = true;

  @override
  Widget build(BuildContext context) {
    final features = _features;
    return ExampleScaffold(
      info: const Text(
        'queryRenderedFeatures returns the features that the map draws at a '
        'point or in a box, topmost first, with their layer and properties. '
        'Tap the map.',
      ),
      options: [
        OptionSlider(
          label: 'Query radius',
          value: _radius,
          min: 0,
          max: 40,
          divisions: 8,
          format: (value) => value == 0 ? 'Point' : '${value.round()} px',
          onChanged: (value) => setState(() => _radius = value),
        ),
        OptionSwitch(
          label: 'Center on tapped points',
          subtitle: 'Eases to a tapped label or icon',
          value: _centerOnPoints,
          onChanged: (value) => setState(() => _centerOnPoints = value),
        ),
        OptionHeading(
          features == null
              ? 'Tap the map'
              : '${features.length} features under the tap',
        ),
        if (features != null)
          for (final feature in features.take(30))
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(
                '${feature.properties['name'] ?? feature.properties['class'] ?? feature.id ?? '–'}',
              ),
              subtitle: Text(
                'Layer ${feature.layerId}, source layer '
                '${feature.sourceLayer ?? '–'}',
              ),
            ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            zoom: 15,
            center: Geographic(lon: 2.2945, lat: 48.8584),
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onClick: _onClick,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onClick(MapEventClick event) async {
    final controller = _controller;
    if (controller == null) return;
    final features = await controller.queryRenderedFeatures(
      _radius == 0
          ? .point(event.screenPoint)
          : .rect(Rect.fromCircle(center: event.screenPoint, radius: _radius)),
    );
    if (!mounted) return;
    setState(() => _features = features);
    if (!_centerOnPoints) return;
    for (final feature in features) {
      if (feature.geometry case Point(:final position)) {
        await controller.animateCamera(
          .position(center: Geographic.from(position)),
          animation: const .ease(duration: Duration(milliseconds: 600)),
        );
        return;
      }
    }
  }
}
