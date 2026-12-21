import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// The railways of Berlin from the vector tiles of the style, drawn by a line
/// layer whose paint properties the options change.
@immutable
class LineLayerPage extends StatefulWidget {
  const LineLayerPage({super.key});

  @override
  State<LineLayerPage> createState() => _LineLayerPageState();
}

class _LineLayerPageState extends State<LineLayerPage> {
  LineStyleLayer? _layer;
  Color _color = _colors.first;
  var _width = 3.0;
  var _opacity = 1.0;
  var _blur = 0.0;
  var _gapWidth = 0.0;
  var _offset = 0.0;
  var _dashed = false;
  LineCap _cap = .round;
  LineJoin _join = .round;

  static const _colors = [
    Color(0xFF285DAA),
    Color(0xFFE53935),
    Color(0xFF43A047),
    Color(0xFF111725),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A line layer on the vector tiles of the style: the source layer '
        '"transportation", filtered to railways. Every option sets one paint '
        'or layout property. A gap width draws two lines with a gap between, '
        'like the casing of a road.',
      ),
      options: [
        OptionColors(
          label: 'Color',
          colors: _colors,
          selected: _color,
          onChanged: (value) {
            setState(() => _color = value);
            _layer?.color = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Width',
          value: _width,
          min: 1,
          max: 12,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _width = value);
            _layer?.width = .literal(value);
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
        OptionSlider(
          label: 'Blur',
          value: _blur,
          min: 0,
          max: 8,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _blur = value);
            _layer?.blur = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Gap width',
          value: _gapWidth,
          min: 0,
          max: 10,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _gapWidth = value);
            _layer?.gapWidth = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Offset',
          value: _offset,
          min: -10,
          max: 10,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _offset = value);
            _layer?.offset = .literal(value);
          },
        ),
        OptionSwitch(
          label: 'Dashed',
          value: _dashed,
          onChanged: (value) {
            setState(() => _dashed = value);
            _layer?.dasharray = value ? const .literal([2, 1]) : null;
          },
        ),
        OptionChoice<LineCap>(
          label: 'Cap',
          values: {for (final cap in LineCap.values) cap: cap.value},
          selected: _cap,
          onChanged: (value) {
            setState(() => _cap = value);
            _layer?.cap = .literal(value);
          },
        ),
        OptionChoice<LineJoin>(
          label: 'Join',
          values: {for (final join in LineJoin.values) join: join.value},
          selected: _join,
          onChanged: (value) {
            setState(() => _join = value);
            _layer?.join = .literal(value);
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 13.39, lat: 52.52),
            zoom: 12.5,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution(), MapScalebar()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    // See https://maplibre.org/maplibre-style-spec/layers/#line
    final layer = LineStyleLayer(
      id: 'railways',
      // The vector source of the style and one of its source layers, see
      // https://openmaptiles.org/schema/#transportation
      sourceId: 'openmaptiles',
      sourceLayerId: 'transportation',
      filter: .equal(.get('class'), const .literal('rail')),
      color: .literal(_color),
      width: .literal(_width),
      opacity: .literal(_opacity),
      blur: .literal(_blur),
      gapWidth: .literal(_gapWidth),
      offset: .literal(_offset),
      dasharray: _dashed ? const .literal([2, 1]) : null,
      cap: .literal(_cap),
      join: .literal(_join),
    );
    // Below the labels of the style.
    final firstLabel = style.layers.whereType<SymbolStyleLayer>().firstOrNull;
    await style.layers.add(layer, belowLayerId: firstLabel?.id);
    _layer = layer;
  }
}
