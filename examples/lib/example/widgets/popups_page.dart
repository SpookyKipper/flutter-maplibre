import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Popups as widgets of a [WidgetLayer]: on a tap on a style layer, on hover,
/// and attached to a widget marker.
@immutable
class PopupsPage extends StatefulWidget {
  const PopupsPage({super.key});

  @override
  State<PopupsPage> createState() => _PopupsPageState();
}

typedef _Place = ({String name, String text, Geographic point});

const _places = <_Place>[
  (
    name: 'Positano',
    text: 'Pastel houses stacked up the cliff above a pebble beach.',
    point: Geographic(lon: 14.4848, lat: 40.6281),
  ),
  (
    name: 'Amalfi',
    text: 'The old maritime republic, with its striped cathedral.',
    point: Geographic(lon: 14.6027, lat: 40.634),
  ),
  (
    name: 'Ravello',
    text: 'The gardens of Villa Rufolo, high above the sea.',
    point: Geographic(lon: 14.6118, lat: 40.6491),
  ),
  (
    name: 'Capri',
    text: 'The island of the Faraglioni rocks and the Blue Grotto.',
    point: Geographic(lon: 14.2427, lat: 40.5507),
  ),
  (
    name: 'Sorrento',
    text: 'Lemon groves on cliffs that face Mount Vesuvius.',
    point: Geographic(lon: 14.3754, lat: 40.6263),
  ),
];

class _PopupsPageState extends State<PopupsPage> {
  /// The place whose popup a tap opened.
  _Place? _tapped;

  /// The place under the mouse.
  _Place? _hovered;

  /// Whether the popup of the widget marker is open.
  var _markerOpen = true;

  @override
  Widget build(BuildContext context) {
    final hovered = _hovered;
    final tapped = _tapped;
    return ExampleScaffold(
      info: const Text(
        'The blue circles are a circle style layer: a tap opens a popup, and '
        'with a mouse, hovering shows the name. The pin is a widget marker '
        'with a popup of its own. Popups are widgets of a WidgetLayer, so '
        'they can hold any widget, such as buttons.',
      ),
      options: [
        OptionSwitch(
          label: 'Popup of the pin',
          value: _markerOpen,
          onChanged: (value) => setState(() => _markerOpen = value),
        ),
        OptionStatus(tapped == null ? 'Tap a circle' : 'Opened ${tapped.name}'),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 14.45, lat: 40.69),
            zoom: 9.6,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        onClick: (_) => setState(() => _tapped = null),
        children: [
          WidgetLayer(
            allowInteraction: true,
            markers: [
              // The widget marker and its popup.
              Marker(
                point: const Geographic(lon: 14.426, lat: 40.821),
                size: const Size(40, 40),
                alignment: Alignment.bottomCenter,
                child: GestureDetector(
                  onTap: () => setState(() => _markerOpen = !_markerOpen),
                  child: const Icon(
                    Icons.location_on,
                    color: Brand.blue,
                    size: 40,
                  ),
                ),
              ),
              if (_markerOpen)
                Marker(
                  // The popup stands above the pin.
                  point: const Geographic(lon: 14.426, lat: 40.821),
                  size: const Size(220, 100),
                  alignment: const Alignment(0, 1.8),
                  child: _Popup(
                    title: 'Mount Vesuvius',
                    text: 'Tap the pin to close and open this popup.',
                    onClose: () => setState(() => _markerOpen = false),
                  ),
                ),
              if (hovered != null && hovered != tapped)
                Marker(
                  point: hovered.point,
                  size: const Size(160, 40),
                  alignment: const Alignment(0, 1.6),
                  child: IgnorePointer(child: _Tooltip(hovered.name)),
                ),
              if (tapped != null)
                Marker(
                  point: tapped.point,
                  size: const Size(220, 100),
                  alignment: const Alignment(0, 1.3),
                  child: _Popup(
                    title: tapped.name,
                    text: tapped.text,
                    onClose: () => setState(() => _tapped = null),
                  ),
                ),
            ],
          ),
          const SourceAttribution(),
        ],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(
      GeoJsonSource.data(
        id: 'places',
        data: .json({
          'type': 'FeatureCollection',
          'features': [
            for (final (index, place) in _places.indexed)
              {
                'type': 'Feature',
                'properties': {'index': index},
                'geometry': {
                  'type': 'Point',
                  'coordinates': [place.point.lon, place.point.lat],
                },
              },
          ],
        }),
      ),
    );
    await style.layers.add(
      CircleStyleLayer(
        id: 'places',
        sourceId: 'places',
        radius: const .literal(9),
        color: const .literal(Brand.blue),
        strokeColor: const .literal(Color(0xFFFFFFFF)),
        strokeWidth: const .literal(3),
        onClick: (event) => setState(() => _tapped = _placeOf(event.feature)),
        onEnter: (event) => setState(() => _hovered = _placeOf(event.feature)),
        onLeave: (_) => setState(() => _hovered = null),
      ),
    );
  }

  static _Place? _placeOf(RenderedFeature feature) =>
      switch (feature.properties['index']) {
        final num index => _places[index.toInt()],
        _ => null,
      };
}

/// A card with a tail that points at the bottom center.
class _Popup extends StatelessWidget {
  const _Popup({required this.title, required this.text, this.onClose});

  final String title;
  final String text;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: Material(
            elevation: 4,
            borderRadius: BorderRadius.circular(12),
            color: theme.colorScheme.surface,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(title, style: theme.textTheme.titleSmall),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        iconSize: 18,
                        tooltip: 'Close',
                        onPressed: onClose,
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodySmall,
                      overflow: TextOverflow.fade,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        CustomPaint(
          size: const Size(16, 8),
          painter: _TailPainter(theme.colorScheme.surface),
        ),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  const _TailPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_TailPainter oldDelegate) => oldDelegate.color != color;
}

/// A small label for the place under the mouse.
class _Tooltip extends StatelessWidget {
  const _Tooltip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Brand.darkBackground,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    ),
  );
}
