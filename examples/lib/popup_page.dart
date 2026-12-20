import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// Popups are markers of a [WidgetLayer] that take pointers, opened by the
/// tap callback of a layer and closed by [MapLibreMap.onClick].
@immutable
class PopupPage extends StatefulWidget {
  const PopupPage({super.key});

  static const location = '/popup';

  @override
  State<PopupPage> createState() => _PopupPageState();
}

/// The look of a popup.
enum _Kind { card, label, actions }

typedef _Place = ({
  String name,
  String description,
  IconData icon,
  Geographic point,
  _Kind kind,
});

/// The height of the marker icon, which the popups leave room for.
const _iconSize = 48.0;

/// The size of the marker of a popup, which holds the popup and the room
/// for the icon below it.
const _popupSize = Size(260, 240);

class _PopupPageState extends State<PopupPage> {
  static const List<_Place> _places = [
    (
      name: 'Konstanz',
      description:
          'The largest town on the lake, with an old town that '
          'survived the wars.',
      icon: Icons.location_city,
      point: Geographic(lon: 9.17, lat: 47.66),
      kind: _Kind.card,
    ),
    (
      name: 'Friedrichshafen',
      description: 'Home of the Zeppelin museum.',
      icon: Icons.flight,
      point: Geographic(lon: 9.48, lat: 47.65),
      kind: _Kind.label,
    ),
    (
      name: 'Bregenz',
      description: 'Known for the opera on its floating lake stage.',
      icon: Icons.theater_comedy,
      point: Geographic(lon: 9.75, lat: 47.5),
      kind: _Kind.actions,
    ),
  ];

  int? _selected;
  MapController? _controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Popups')),
      body: MapLibreMap(
        options: const MapOptions(
          initCamera: CameraUpdate.position(
            zoom: 8,
            center: Geographic(lon: 9.45, lat: 47.6),
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        // A tap on the map closes the popup. It comes before the tap on a
        // marker, which then opens the marker's popup.
        onClick: (_) => setState(() => _selected = null),
        layers: [
          MarkerLayer(
            points: [
              for (final place in _places)
                Feature(geometry: Point(place.point)),
            ],
            iconAllowOverlap: const .literal(true),
            icon: const .iconData(Icons.location_on, color: Colors.red),
            iconAnchor: const .literal(IconAnchor.bottom),
            onClick: (event) => setState(() => _selected = event.index),
          ),
        ],
        children: [
          WidgetLayer(
            // The popups take taps, so their buttons work.
            allowInteraction: true,
            markers: [
              if (_selected case final selected?)
                Marker(
                  point: _places[selected].point,
                  size: _popupSize,
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: _iconSize),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: _popup(_places[selected]),
                    ),
                  ),
                ),
            ],
          ),
          const SourceAttribution(),
        ],
      ),
    );
  }

  void _close() => setState(() => _selected = null);

  Widget _popup(_Place place) {
    final theme = Theme.of(context);
    return switch (place.kind) {
      _Kind.card => _Bubble(
        color: theme.colorScheme.surface,
        child: SizedBox(
          width: 240,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 56,
                color: theme.colorScheme.primaryContainer,
                alignment: Alignment.center,
                child: Icon(
                  place.icon,
                  size: 32,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        place.name,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      tooltip: 'Close',
                      onPressed: _close,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Text(
                  place.description,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      ),
      _Kind.label => _Bubble(
        color: theme.colorScheme.inverseSurface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                place.icon,
                size: 18,
                color: theme.colorScheme.onInverseSurface,
              ),
              const SizedBox(width: 8),
              Text(
                place.name,
                style: TextStyle(color: theme.colorScheme.onInverseSurface),
              ),
            ],
          ),
        ),
      ),
      _Kind.actions => _Bubble(
        color: theme.colorScheme.surface,
        child: SizedBox(
          width: 220,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(place.name, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(place.description, style: theme.textTheme.bodySmall),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(onPressed: _close, child: const Text('Close')),
                    TextButton(
                      onPressed: () => _controller?.animateCamera(
                        CameraUpdate.position(center: place.point, zoom: 12),
                      ),
                      child: const Text('Zoom in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    };
  }
}

/// A rounded box with a shadow and a tip at the middle of its bottom edge,
/// which points at the location of the popup.
class _Bubble extends StatelessWidget {
  const _Bubble({required this.color, required this.child});

  static const _tip = Size(16, 8);

  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // The decoration takes the taps on the whole box, also on its
        // padding, so they never reach the map and close the popup.
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
            boxShadow: const [
              BoxShadow(
                color: Color(0x40000000),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: child,
        ),
        CustomPaint(size: _tip, painter: _TipPainter(color)),
      ],
    );
  }
}

class _TipPainter extends CustomPainter {
  const _TipPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TipPainter oldDelegate) => color != oldDelegate.color;
}
