import 'package:flutter/services.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Lake Constance as a filled polygon, darker under the mouse.
@immutable
class FillLayerPage extends StatefulWidget {
  const FillLayerPage({super.key});

  @override
  State<FillLayerPage> createState() => _FillLayerPageState();
}

class _FillLayerPageState extends State<FillLayerPage> {
  static const _layerId = 'lake-constance';
  static const _sourceId = 'lake-constance';

  MapController? _controller;
  FillStyleLayer? _layer;
  String _status = 'Tap the map.';
  Color _color = _colors.first;
  var _opacity = 0.7;
  Color _outline = const Color(0xFF285DAA);
  var _antialias = true;
  var _pattern = false;

  static const _colors = [
    Color(0xFF95BEFA),
    Color(0xFF4DB6AC),
    Color(0xFFFFB74D),
    Color(0xFFE57373),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A fill layer draws the polygons of a GeoJSON source. Feature state '
        'darkens the lake under the mouse; a query tells whether a tap hit '
        'it. The options set the paint properties of the layer; the pattern '
        'is an image of the style, drawn from a Flutter icon.',
      ),
      options: [
        OptionStatus(_status),
        OptionColors(
          label: 'Fill color',
          colors: _colors,
          selected: _color,
          onChanged: (value) {
            setState(() => _color = value);
            _layer?.color = _colorOf(value);
          },
        ),
        OptionSlider(
          label: 'Opacity',
          value: _opacity,
          min: 0,
          max: 1,
          onChanged: (value) {
            setState(() => _opacity = value);
            _layer?.opacity = .literal(value);
          },
        ),
        OptionColors(
          label: 'Outline color',
          colors: const [
            Color(0xFF285DAA),
            Color(0xFF111725),
            Color(0xFFFFFFFF),
          ],
          selected: _outline,
          onChanged: (value) {
            setState(() => _outline = value);
            _layer?.outlineColor = .literal(value);
          },
        ),
        OptionSwitch(
          label: 'Pattern',
          subtitle: 'An image of the style instead of the color',
          value: _pattern,
          onChanged: (value) {
            setState(() => _pattern = value);
            _layer?.pattern = value ? const .literal('waves') : null;
          },
        ),
        OptionSwitch(
          label: 'Antialias',
          subtitle: 'Smooth edges',
          value: _antialias,
          onChanged: (value) {
            setState(() => _antialias = value);
            _layer?.antialias = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 9.3,
            center: Geographic(lon: 9.35, lat: 47.62),
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        onStyleLoaded: _onStyleLoaded,
        onClick: (event) async {
          final features = await _controller?.queryRenderedFeatures(
            .point(event.screenPoint),
            layerIds: [_layerId],
          );
          if (!mounted || features == null) return;
          setState(
            () => _status = features.isEmpty
                ? 'Tapped outside of Lake Constance.'
                : 'Tapped on Lake Constance.',
          );
        },
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    final geojson = await rootBundle.loadString(
      'assets/geojson/lake-constance.json',
    );
    await style.sources.add(
      GeoJsonSource.data(id: _sourceId, data: .text(geojson)),
    );
    await style.addImageFromIconData(
      id: 'waves',
      iconData: Icons.waves,
      size: 24,
      color: const Color(0xFF285DAA),
    );
    final layer = FillStyleLayer(
      id: _layerId,
      sourceId: _sourceId,
      color: _colorOf(_color),
      opacity: .literal(_opacity),
      outlineColor: .literal(_outline),
      antialias: .literal(_antialias),
      pattern: _pattern ? const .literal('waves') : null,
      onEnter: (event) =>
          style.sources.setFeatureState(.of(event.feature), {'hover': true}),
      onLeave: (event) =>
          style.sources.setFeatureState(.of(event.feature), {'hover': false}),
    );
    await style.layers.add(layer);
    _layer = layer;
  }

  /// [color], darker while the mouse is over the lake: the feature state
  /// changes the color without touching the data of the source.
  static Expression<Color> _colorOf(Color color) => .select([
    (
      Expression.equal(.featureState('hover'), const .literal(true)),
      .literal(Color.lerp(color, const Color(0xFF111725), 0.4)!),
    ),
  ], fallback: .literal(color));
}
