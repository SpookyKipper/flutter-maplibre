import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// A month of earthquakes as a heatmap, as clusters and as circles sized by
/// their magnitude.
final earthquakesShowcase = Showcase(
  id: 'earthquakes',
  title: 'Earthquakes',
  description:
      'A month of earthquakes from a GeoJSON file, drawn as a heatmap, as '
      'clusters and as circles sized by their magnitude.',
  scenes: _scenes,
  map: (scene, revision) => _EarthquakesMap(scene: scene, revision: revision),
);

enum _Mode { heatmap, clusters, circles }

/// A scene and how it draws the earthquakes.
class _QuakeScene extends Scene {
  const _QuakeScene({
    required this.mode,
    required super.title,
    required super.caption,
    required super.camera,
  });

  final _Mode mode;
}

const _scenes = [
  _QuakeScene(
    mode: _Mode.heatmap,
    title: 'Heatmap',
    caption:
        'A heatmap layer weighs each earthquake by its magnitude. The Ring '
        'of Fire glows around the Pacific.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -150, lat: 30),
      zoom: 1.4,
      bearing: 0,
      pitch: 0,
    ),
  ),
  _QuakeScene(
    mode: _Mode.clusters,
    title: 'Clusters',
    caption:
        'The GeoJSON source clusters nearby points. Tap a cluster to zoom '
        'in until it splits.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -140, lat: 52),
      zoom: 3,
      bearing: 0,
      pitch: 0,
    ),
  ),
  _QuakeScene(
    mode: _Mode.circles,
    title: 'Magnitudes',
    caption:
        'A circle per earthquake, its radius and color from its magnitude. '
        'Tap one for details.',
    camera: CameraUpdate.position(
      center: Geographic(lon: -150.5, lat: 61.5),
      zoom: 5.5,
      bearing: -15,
      pitch: 40,
    ),
  ),
];

class _EarthquakesMap extends ShowcaseMap {
  const _EarthquakesMap({required super.scene, required super.revision});

  @override
  List<Scene> get scenes => _scenes;

  @override
  State<_EarthquakesMap> createState() => _EarthquakesMapState();
}

class _EarthquakesMapState extends State<_EarthquakesMap> with SceneCamera {
  StyleController? _style;
  Map<String, Object?>? _selected;

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return MapLibreMap(
      options: MapOptions(
        gestures: ShowcaseGestures.of(context),
        style: ExampleData.positron,
        maxPitch: const .fixed(80),
        bearingLimit: const .free(),
        initCamera: widget.initCamera,
      ),
      onMapCreated: onMapCreated,
      onStyleLoaded: _onStyleLoaded,
      onClick: (_) => setState(() => _selected = null),
      children: [
        if (selected != null)
          Positioned(
            top: 12 + ShowcaseInset.topOf(context),
            left: 12,
            child: _QuakeCard(
              properties: selected,
              onClose: () => setState(() => _selected = null),
            ),
          ),
        const SourceAttribution(),
      ],
    );
  }

  @override
  void onScene(int index) {
    setState(() => _selected = null);
    _applyMode();
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(
      const GeoJsonSource.url(id: 'quakes', url: ExampleData.earthquakes),
    );
    await style.sources.add(
      const GeoJsonSource.url(
        id: 'quake-clusters',
        url: ExampleData.earthquakes,
        cluster: GeoJsonCluster(maxZoom: 14),
      ),
    );
    await style.batch(() {
      style.layers
        ..add(_heatmap())
        ..add(
          CircleStyleLayer(
            id: 'quake-circles',
            sourceId: 'quakes',
            radius: .interpolate(const .linear(), .get('mag').asNumber(), {
              1: const .literal(3),
              6: const .literal(18),
            }),
            color: _magnitudeColor,
            opacity: const .literal(0.85),
            strokeColor: const .literal(Colors.white),
            strokeWidth: const .literal(0.5),
            onClick: (event) =>
                setState(() => _selected = event.feature.properties),
          ),
        )
        ..add(
          CircleStyleLayer(
            id: 'clusters',
            sourceId: 'quake-clusters',
            filter: .has('point_count'),
            color: .step(
              .get('point_count').asNumber(),
              const .literal(Color(0xFF95BEFA)),
              {
                100: const .literal(Color(0xFF5B8EDB)),
                750: const .literal(Color(0xFF285DAA)),
              },
            ),
            radius: .step(.get('point_count').asNumber(), const .literal(16), {
              100: const .literal(22),
              750: const .literal(30),
            }),
            strokeColor: const .literal(Color(0xCCFFFFFF)),
            strokeWidth: const .literal(2),
            onClick: _zoomIntoCluster,
          ),
        )
        ..add(
          SymbolStyleLayer(
            id: 'cluster-count',
            sourceId: 'quake-clusters',
            filter: .has('point_count'),
            textField: .get('point_count_abbreviated').asString(),
            textFont: const .literal(ExampleData.font),
            textSize: const .literal(12),
            textColor: const .literal(Colors.white),
          ),
        )
        ..add(
          CircleStyleLayer(
            id: 'unclustered',
            sourceId: 'quake-clusters',
            filter: Expression.has('point_count').not(),
            color: _magnitudeColor,
            radius: const .literal(5),
            strokeColor: const .literal(Colors.white),
            strokeWidth: const .literal(1),
            onClick: (event) =>
                setState(() => _selected = event.feature.properties),
          ),
        );
    });
    _style = style;
    _applyMode();
  }

  /// Shows the layers of the mode of the current scene.
  void _applyMode() {
    final style = _style;
    if (style == null) return;
    final mode = _scenes[widget.scene].mode;
    void show(String id, bool visible) => style.layers[id]?.visible = visible;
    show('quake-heatmap', mode == _Mode.heatmap);
    show('quake-circles', mode == _Mode.circles);
    for (final id in ['clusters', 'cluster-count', 'unclustered']) {
      show(id, mode == _Mode.clusters);
    }
  }

  Future<void> _zoomIntoCluster(StyleLayerFeatureEvent event) async {
    final controller = this.controller;
    final id = event.feature.properties['cluster_id'];
    if (controller == null || id is! num) return;
    final zoom = await controller.getClusterExpansionZoom(
      'quake-clusters',
      id.toInt(),
    );
    await controller.animateCamera(
      CameraUpdate.position(center: event.point, zoom: zoom),
    );
  }
}

class _QuakeCard extends StatelessWidget {
  const _QuakeCard({required this.properties, required this.onClose});

  final Map<String, Object?> properties;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final magnitude = properties['mag'];
    final time = properties['time'];
    final date = time is num
        ? DateTime.fromMillisecondsSinceEpoch(time.toInt(), isUtc: true)
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Magnitude $magnitude',
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onClose,
                ),
              ],
            ),
            if (date != null)
              Text(
                '${date.toIso8601String().substring(0, 16).replaceFirst('T', ' ')} UTC',
              ),
            Text('Id ${properties['id']}', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

final Expression<Color> _magnitudeColor = .interpolate(
  const .linear(),
  .get('mag').asNumber(),
  {
    1: const .literal(Color(0xFF95BEFA)),
    3: const .literal(Color(0xFFFDDBC7)),
    4.5: const .literal(Color(0xFFEF8A62)),
    6: const .literal(Color(0xFFB2182B)),
  },
);

HeatmapStyleLayer _heatmap() => HeatmapStyleLayer(
  id: 'quake-heatmap',
  sourceId: 'quakes',
  weight: .interpolate(const .linear(), .get('mag').asNumber(), {
    0: const .literal(0),
    6: const .literal(1),
  }),
  intensity: .interpolate(const .linear(), .zoom(), {
    0: const .literal(1),
    9: const .literal(3),
  }),
  color: .interpolate(const .linear(), .heatmapDensity(), {
    0: const .literal(Color(0x00285DAA)),
    0.2: const .literal(Color(0xFF285DAA)),
    0.4: const .literal(Color(0xFF95BEFA)),
    0.6: const .literal(Color(0xFFFDDBC7)),
    0.8: const .literal(Color(0xFFEF8A62)),
    1: const .literal(Color(0xFFB2182B)),
  }),
  radius: .interpolate(const .linear(), .zoom(), {
    0: const .literal(4),
    9: const .literal(24),
  }),
);
