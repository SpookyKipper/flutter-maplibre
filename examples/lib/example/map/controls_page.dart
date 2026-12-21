import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/shell.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// The ready-made controls of the package, placed with [MapAlign].
@immutable
class ControlsPage extends StatefulWidget {
  const ControlsPage({super.key});

  @override
  State<ControlsPage> createState() => _ControlsPageState();
}

class _ControlsPageState extends State<ControlsPage> {
  var _compass = true;
  var _hideCompassNorth = false;
  var _buttons = true;
  var _scalebar = true;
  ScaleBarUnit _units = ScaleBarUnit.metric;
  var _attribution = true;
  var _keepAttribution = false;
  Alignment _corner = Alignment.topRight;
  var _globe = false;
  var _terrain = false;
  StyleController? _style;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Each control places itself, or a MapAlign stacks several of them in '
        'one corner without overlap. They take colors and text styles, not '
        'a theme. The buttons also switch the globe, 3D terrain and '
        'fullscreen; the app decides what each of them does.',
      ),
      options: [
        OptionChoice<Alignment>(
          label: 'Corner of the compass and the buttons',
          values: {
            Alignment.topLeft: 'Top left',
            Alignment.topRight: 'Top right',
            Alignment.bottomRight: 'Bottom right',
          },
          selected: _corner,
          onChanged: (value) => setState(() => _corner = value),
        ),
        OptionSwitch(
          label: 'Compass',
          value: _compass,
          onChanged: (value) => setState(() => _compass = value),
        ),
        OptionSwitch(
          label: 'Hide the compass while north is up',
          value: _hideCompassNorth,
          onChanged: _compass
              ? (value) => setState(() => _hideCompassNorth = value)
              : null,
        ),
        OptionSwitch(
          label: 'Zoom buttons',
          value: _buttons,
          onChanged: (value) => setState(() => _buttons = value),
        ),
        OptionSwitch(
          label: 'Scale bar',
          value: _scalebar,
          onChanged: (value) => setState(() => _scalebar = value),
        ),
        OptionChoice<ScaleBarUnit>(
          label: 'Units',
          values: const {
            ScaleBarUnit.metric: 'Metric',
            ScaleBarUnit.imperial: 'Imperial',
          },
          selected: _units,
          onChanged: (value) => setState(() => _units = value),
        ),
        OptionSwitch(
          label: 'Attribution',
          value: _attribution,
          onChanged: (value) => setState(() => _attribution = value),
        ),
        OptionSwitch(
          label: 'Keep the attribution open',
          value: _keepAttribution,
          onChanged: _attribution
              ? (value) => setState(() => _keepAttribution = value)
              : null,
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          bearingLimit: .free(),
          initCamera: CameraUpdate.position(
            center: Geographic(lon: -43.2, lat: -22.95),
            zoom: 11.5,
            bearing: 30,
            pitch: 50,
          ),
        ),
        onStyleLoaded: (style) async {
          _style = style;
          if (_globe) style.setProjection(const .literal(.globe));
          await style.sources.add(ExampleData.terrain());
          _applyTerrain();
        },
        children: [
          MapAlign(
            alignment: _corner,
            children: [
              if (_compass) MapCompass(hideIfRotatedNorth: _hideCompassNorth),
              if (_buttons)
                ValueListenableBuilder(
                  valueListenable: appFullscreen,
                  builder: (context, fullscreen, _) => MapControlButtons(
                    globe: _globe,
                    onGlobePressed: () {
                      setState(() => _globe = !_globe);
                      _style?.setProjection(
                        .literal(_globe ? .globe : .mercator),
                      );
                    },
                    terrain: _terrain,
                    onTerrainPressed: () {
                      setState(() => _terrain = !_terrain);
                      _applyTerrain();
                    },
                    fullscreen: fullscreen,
                    onFullscreenPressed: () =>
                        appFullscreen.value = !appFullscreen.value,
                  ),
                ),
            ],
          ),
          if (_scalebar) MapScalebar(units: _units),
          if (_attribution)
            SourceAttribution(
              // A new state, so that a changed value takes effect.
              key: ValueKey(_keepAttribution),
              keepExpanded: _keepAttribution,
            ),
        ],
      ),
    );
  }

  void _applyTerrain() => _style?.setTerrain(
    _terrain ? const StyleTerrain(sourceId: ExampleData.terrainId) : null,
  );
}
