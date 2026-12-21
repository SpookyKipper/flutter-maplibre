import 'package:http/http.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Highlights US states on hover and selection with feature state.
@immutable
class FeatureStatePage extends StatefulWidget {
  const FeatureStatePage({super.key});

  @override
  State<FeatureStatePage> createState() => _FeatureStatePageState();
}

class _FeatureStatePageState extends State<FeatureStatePage> {
  static const _sourceId = 'countries';
  static const _color = Color(0xFF285DAA);

  /// The countries of Africa, each with an id, which feature state needs.
  late final Future<List<Feature>> _countries = _loadCountries();

  /// The selected country, whose name the page shows.
  RenderedFeature? _selected;
  Object? _error;

  static Future<List<Feature>> _loadCountries() async {
    final response = await get(Uri.parse(ExampleData.countries));
    if (response.statusCode != 200) {
      throw Exception('Loading the countries failed: ${response.statusCode}');
    }
    final countries = FeatureCollection.parse(response.body).features
        .where((country) => country.properties['CONTINENT'] == 'Africa');
    return [
      for (final (index, country) in countries.indexed)
        Feature(
          id: index,
          geometry: country.geometry,
          properties: {'name': country.properties['NAME']},
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected?.properties['name'];
    return ExampleScaffold(
      info: const Text(
        'Feature state changes how a country is drawn without touching the '
        'data of the source, and without rebuilding a widget. The fill and '
        'the border read the hover and selected states.',
      ),
      options: [
        OptionStatus(
          _error?.toString() ??
              (selected == null
                  ? 'Hover over a country with the mouse, or tap one.'
                  : 'Selected $selected.'),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.positron,
          initCamera: CameraUpdate.position(
            zoom: 2.6,
            center: Geographic(lon: 18, lat: 2),
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution(), MapControlButtons()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    final List<Feature> countries;
    try {
      countries = await _countries;
    } on Object catch (error) {
      if (mounted) setState(() => _error = error);
      return;
    }
    await style.sources.add(
      GeoJsonSource.data(
        id: _sourceId,
        data: .featureCollection(FeatureCollection(countries)),
      ),
    );
    // Feature state changes how a state is drawn without touching the data
    // of the source, and without rebuilding a widget.
    final highlighted = Expression.any([
      Expression.equal(.featureState('hover'), const .literal(true)),
      Expression.equal(.featureState('selected'), const .literal(true)),
    ]);
    await style.layers.add(
      FillStyleLayer(
        id: 'country-fills',
        sourceId: _sourceId,
        color: const .literal(_color),
        opacity: .select([
          (highlighted, const .literal(1)),
        ], fallback: const .literal(0.5)),
        onEnter: (event) =>
            style.sources.setFeatureState(.of(event.feature), {'hover': true}),
        onLeave: (event) =>
            style.sources.removeFeatureState(.of(event.feature), key: 'hover'),
        onClick: (event) {
          if (_selected case final previous?) {
            style.sources.removeFeatureState(.of(previous), key: 'selected');
          }
          style.sources.setFeatureState(.of(event.feature), {'selected': true});
          setState(() => _selected = event.feature);
        },
      ),
    );
    await style.layers.add(
      LineStyleLayer(
        id: 'country-borders',
        sourceId: _sourceId,
        color: const .literal(_color),
        width: .select([
          (highlighted, const .literal(2)),
        ], fallback: const .literal(1)),
      ),
    );
  }
}
