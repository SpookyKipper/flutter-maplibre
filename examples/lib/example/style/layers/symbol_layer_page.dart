import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Icons and labels of a symbol layer, from a GeoJSON source.
@immutable
class SymbolLayerPage extends StatefulWidget {
  const SymbolLayerPage({super.key});

  @override
  State<SymbolLayerPage> createState() => _SymbolLayerPageState();
}

class _SymbolLayerPageState extends State<SymbolLayerPage> {
  StyleController? _style;
  SymbolStyleLayer? _layer;

  /// Whether labels fade in and out as their collisions change.
  var _placementTransitions = true;
  var _allowOverlap = false;
  var _iconSize = 1.0;
  Color _iconColor = _iconColors.first;
  var _textSize = 14.0;
  var _haloWidth = 1.5;
  var _letterSpacing = 0.0;
  TextTransform _transform = .none;
  TextAnchor _textAnchor = .top;

  static const _iconColors = [
    Color(0xFF285DAA),
    Color(0xFFE53935),
    Color(0xFF43A047),
    Color(0xFF111725),
  ];

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The icon is an image drawn from a Flutter icon and added to the '
        'style as a signed distance field, so the layer can color it. Without '
        'overlap, symbols that collide are hidden: zoom out to see it.',
      ),
      options: [
        OptionSwitch(
          label: 'Allow overlap',
          value: _allowOverlap,
          onChanged: (value) {
            setState(() => _allowOverlap = value);
            _layer
              ?..iconAllowOverlap = .literal(value)
              ..textAllowOverlap = .literal(value);
          },
        ),
        OptionSwitch(
          label: 'Fade labels',
          subtitle: 'Placement transitions of the style',
          value: _placementTransitions,
          onChanged: (enabled) {
            setState(() => _placementTransitions = enabled);
            _style?.setPlacementTransitions(enabled: enabled);
          },
        ),
        OptionSlider(
          label: 'Icon size',
          value: _iconSize,
          min: 0.5,
          max: 2,
          onChanged: (value) {
            setState(() => _iconSize = value);
            _layer?.iconSize = .literal(value);
          },
        ),
        OptionColors(
          label: 'Icon color',
          colors: _iconColors,
          selected: _iconColor,
          onChanged: (value) {
            setState(() => _iconColor = value);
            _layer?.iconColor = .literal(value);
          },
        ),
        const OptionHeading('Text'),
        OptionSlider(
          label: 'Text size',
          value: _textSize,
          min: 8,
          max: 28,
          format: (value) => '${value.round()} px',
          onChanged: (value) {
            setState(() => _textSize = value);
            _layer?.textSize = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Halo width',
          value: _haloWidth,
          min: 0,
          max: 4,
          format: (value) => '${value.toStringAsFixed(1)} px',
          onChanged: (value) {
            setState(() => _haloWidth = value);
            _layer?.textHaloWidth = .literal(value);
          },
        ),
        OptionSlider(
          label: 'Letter spacing',
          value: _letterSpacing,
          min: 0,
          max: 0.5,
          format: (value) => '${value.toStringAsFixed(2)} em',
          onChanged: (value) {
            setState(() => _letterSpacing = value);
            _layer?.textLetterSpacing = .literal(value);
          },
        ),
        OptionChoice<TextTransform>(
          label: 'Transform',
          values: const {
            TextTransform.none: 'None',
            TextTransform.uppercase: 'Uppercase',
            TextTransform.lowercase: 'Lowercase',
          },
          selected: _transform,
          onChanged: (value) {
            setState(() => _transform = value);
            _layer?.textTransform = .literal(value);
          },
        ),
        OptionChoice<TextAnchor>(
          label: 'Text below or beside the icon',
          values: const {TextAnchor.top: 'Below', TextAnchor.left: 'Right'},
          selected: _textAnchor,
          onChanged: (value) {
            setState(() => _textAnchor = value);
            _layer
              ?..textAnchor = .literal(value)
              ..textOffset = .literal(_textOffset(value));
          },
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 4.6,
            center: Geographic(lon: 16, lat: 60),
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    _style = style;
    // A newly loaded style fades its labels again.
    if (!_placementTransitions) {
      await style.setPlacementTransitions(enabled: false);
    }
    await style.addImageFromIconData(
      id: 'pin',
      iconData: Icons.location_on,
      // White on transparent: the layer colors it with iconColor.
      color: const Color(0xFFFFFFFF),
      options: const StyleImageOptions(sdf: true),
    );
    await style.sources.add(
      GeoJsonSource.data(
        id: 'cities',
        data: .json({
          'type': 'FeatureCollection',
          'features': [
            for (final (name, lon, lat) in _cities)
              {
                'type': 'Feature',
                'properties': {'name': name},
                'geometry': {
                  'type': 'Point',
                  'coordinates': [lon, lat],
                },
              },
          ],
        }),
      ),
    );
    // See https://maplibre.org/maplibre-style-spec/layers/#symbol
    final layer = SymbolStyleLayer(
      id: 'cities',
      sourceId: 'cities',
      iconImage: const .literal('pin'),
      iconSize: .literal(_iconSize),
      iconAnchor: const .literal(IconAnchor.bottom),
      iconAllowOverlap: .literal(_allowOverlap),
      iconColor: .literal(_iconColor),
      textField: .get('name').asString(),
      textFont: const .literal(ExampleData.font),
      textSize: .literal(_textSize),
      textAnchor: .literal(_textAnchor),
      textOffset: .literal(_textOffset(_textAnchor)),
      textLetterSpacing: .literal(_letterSpacing),
      textTransform: .literal(_transform),
      textAllowOverlap: .literal(_allowOverlap),
      textColor: const .literal(Color(0xFF111725)),
      textHaloColor: const .literal(Color(0xFFFFFFFF)),
      textHaloWidth: .literal(_haloWidth),
    );
    await style.layers.add(layer);
    _layer = layer;
  }

  /// Moves text that starts at the right of the point beside the icon,
  /// which sits on top of the point.
  static Offset _textOffset(TextAnchor anchor) =>
      anchor == .left ? const Offset(1, -1.2) : Offset.zero;
}

const _cities = [
  ('Oslo', 10.75, 59.91),
  ('Bergen', 5.32, 60.39),
  ('Stavanger', 5.73, 58.97),
  ('Trondheim', 10.4, 63.43),
  ('Tromsø', 18.96, 69.65),
  ('Stockholm', 18.07, 59.33),
  ('Gothenburg', 11.97, 57.71),
  ('Malmö', 13.0, 55.6),
  ('Uppsala', 17.64, 59.86),
  ('Umeå', 20.26, 63.83),
  ('Luleå', 22.15, 65.58),
  ('Copenhagen', 12.57, 55.68),
  ('Aarhus', 10.2, 56.16),
  ('Odense', 10.39, 55.4),
  ('Helsinki', 24.94, 60.17),
  ('Tampere', 23.76, 61.5),
  ('Turku', 22.27, 60.45),
  ('Oulu', 25.47, 65.01),
  ('Tallinn', 24.75, 59.44),
  ('Riga', 24.11, 56.95),
];
