import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Switches the language of the labels and draws a label of mixed fonts.
@immutable
class LabelsPage extends StatefulWidget {
  const LabelsPage({super.key});

  @override
  State<LabelsPage> createState() => _LabelsPageState();
}

class _LabelsPageState extends State<LabelsPage> {
  StyleController? _style;

  /// The text field of each symbol layer of the style, by layer id.
  final _originalLabels = <String, Expression<String>?>{};
  var _language = '';

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'OpenStreetMap stores names in many languages, such as name:en. '
        "Switching the language rewrites the text field of the style's "
        "symbol layers. The device's fonts draw the Japanese labels, so they "
        'show without downloading glyphs.',
      ),
      options: [
        OptionChoice<String>(
          label: 'Language of the labels',
          values: const {
            '': 'Local',
            'en': 'English',
            'de': 'German',
            'ja': 'Japanese',
            'ko': 'Korean',
          },
          selected: _language,
          onChanged: _setLanguage,
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 139.767, lat: 35.681),
            zoom: 12,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [MapScalebar(), SourceAttribution(), MapCompass()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    _style = style;
    _originalLabels
      ..clear()
      ..addAll({
        for (final layer in style.layers.whereType<SymbolStyleLayer>())
          layer.id: layer.textField,
      });
    if (_language.isNotEmpty) _setLanguage(_language);

    // A label of two sizes and colors, with a line break.
    await style.sources.add(
      const GeoJsonSource.data(
        id: 'station',
        data: .json({
          'type': 'Point',
          'coordinates': [139.7671, 35.6812],
        }),
      ),
    );
    await style.layers.add(
      SymbolStyleLayer(
        id: 'station',
        sourceId: 'station',
        textField: .format([
          const FormatSection(
            .literal('Tokyo Station\n'),
            fontScale: .literal(1.3),
            textColor: .literal(Color(0xFF285DAA)),
          ),
          const FormatSection(
            .literal('東京駅'),
            textColor: .literal(Color(0xFF111725)),
          ),
        ]),
        textFont: const .literal(ExampleData.font),
        textSize: const .literal(16),
        textHaloColor: const .literal(Color(0xFFFFFFFF)),
        textHaloWidth: const .literal(2),
        textAllowOverlap: const .literal(true),
      ),
    );
  }

  void _setLanguage(String language) {
    setState(() => _language = language);
    final style = _style;
    if (style == null) return;
    style.batch(() {
      for (final MapEntry(key: id, value: original)
          in _originalLabels.entries) {
        final layer = style.layers.get<SymbolStyleLayer>(id);
        if (layer == null || original == null) continue;
        layer.textField = language.isEmpty
            ? original
            : .coalesce([
                .get('name:$language').asString(),
                .get('name').asString(),
              ]);
      }
    });
  }
}
