import 'dart:async';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/map_styles.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Styles of several providers, by the tile schema they are made for.
@immutable
class MapStylesPage extends StatefulWidget {
  const MapStylesPage({super.key});

  @override
  State<MapStylesPage> createState() => _MapStylesPageState();
}

class _MapStylesPageState extends State<MapStylesPage> {
  SchemaStyle _style = tileSchemas.first.styles.first;
  var _globe = false;
  StyleController? _controller;
  MapController? _map;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExampleScaffold(
      info: const Text(
        'A style is made for a tile schema, the layers and attributes that '
        'its vector tiles hold. The map loads the new style when '
        'MapOptions.style changes. Styles with a key need your own key in '
        'your app.',
      ),
      options: [
        OptionSwitch(
          label: 'Globe',
          subtitle: 'Zooms out to show it: the globe turns flat around zoom 12',
          value: _globe,
          onChanged: (value) {
            setState(() => _globe = value);
            _applyProjection();
            if (value) {
              unawaited(
                _map?.animateCamera(
                  const CameraUpdate.position(zoom: 3),
                  animation: const CameraAnimation.fly(),
                ),
              );
            }
          },
        ),
        for (final schema in tileSchemas) ...[
          OptionHeading(schema.name),
          Text(
            schema.description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final style in schema.styles)
                ChoiceChip(
                  label: Text(style.name),
                  tooltip: style.provider,
                  selected: identical(style, _style),
                  onSelected: (_) => setState(() => _style = style),
                ),
            ],
          ),
        ],
      ],
      body: MapLibreMap(
        options: MapOptions(
          style: _style.style,
          initCamera: const CameraUpdate.position(
            center: Geographic(lon: 28.98, lat: 41.01),
            zoom: 12.5,
          ),
        ),
        onMapCreated: (controller) => _map = controller,
        onStyleLoaded: (style) {
          _controller = style;
          _applyProjection();
        },
        children: const [MapScalebar(), SourceAttribution(), MapCompass()],
      ),
    );
  }

  /// Every style that loads starts with its own projection.
  void _applyProjection() => _controller?.setProjection(
    .literal(_globe ? MapProjection.globe : MapProjection.mercator),
  );
}
