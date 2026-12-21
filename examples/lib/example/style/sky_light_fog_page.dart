import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// The sky, the fog and the light of a style.
@immutable
class SkyLightFogPage extends StatefulWidget {
  const SkyLightFogPage({super.key});

  @override
  State<SkyLightFogPage> createState() => _SkyLightFogPageState();
}

/// A look of the sky, the fog and the light: what the sliders show.
@immutable
class _Look {
  const _Look({
    required this.sky,
    required this.horizon,
    required this.fog,
    required this.light,
    required this.skyHorizonBlend,
    required this.horizonFogBlend,
    required this.fogGroundBlend,
    required this.azimuth,
    required this.polar,
    required this.intensity,
  });

  final Color sky;
  final Color horizon;
  final Color fog;
  final Color light;
  final double skyHorizonBlend;
  final double horizonFogBlend;
  final double fogGroundBlend;
  final double azimuth;
  final double polar;
  final double intensity;

  _Look copyWith({
    double? skyHorizonBlend,
    double? horizonFogBlend,
    double? fogGroundBlend,
    double? azimuth,
    double? polar,
    double? intensity,
  }) => _Look(
    sky: sky,
    horizon: horizon,
    fog: fog,
    light: light,
    skyHorizonBlend: skyHorizonBlend ?? this.skyHorizonBlend,
    horizonFogBlend: horizonFogBlend ?? this.horizonFogBlend,
    fogGroundBlend: fogGroundBlend ?? this.fogGroundBlend,
    azimuth: azimuth ?? this.azimuth,
    polar: polar ?? this.polar,
    intensity: intensity ?? this.intensity,
  );
}

const _presets = <String, _Look>{
  'Day': _Look(
    sky: Color(0xFF5E93D1),
    horizon: Color(0xFFE3ECF6),
    fog: Color(0xFFE3ECF6),
    light: Color(0xFFFFFFFF),
    skyHorizonBlend: 0.6,
    horizonFogBlend: 0.5,
    fogGroundBlend: 0.6,
    azimuth: 210,
    polar: 30,
    intensity: 0.5,
  ),
  'Sunset': _Look(
    sky: Color(0xFF3B4A8C),
    horizon: Color(0xFFF2A65A),
    fog: Color(0xFFF6C99B),
    light: Color(0xFFFFB070),
    skyHorizonBlend: 0.8,
    horizonFogBlend: 0.7,
    fogGroundBlend: 0.4,
    azimuth: 280,
    polar: 75,
    intensity: 0.7,
  ),
  'Night': _Look(
    sky: Color(0xFF111725),
    horizon: Color(0xFF285DAA),
    fog: Color(0xFF1B2333),
    light: Color(0xFF8090FF),
    skyHorizonBlend: 0.3,
    horizonFogBlend: 0.4,
    fogGroundBlend: 0.8,
    azimuth: 120,
    polar: 50,
    intensity: 0.25,
  ),
};

class _SkyLightFogPageState extends State<SkyLightFogPage> {
  StyleController? _style;
  String? _preset = 'Day';
  _Look _look = _presets['Day']!;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'The sky shows above the horizon once the map is tilted. The fog '
        'fades the terrain in the distance into the fog color. The light '
        'shades the 3D buildings; its position is an azimuth and a polar '
        'angle. Each property can transition.',
      ),
      options: [
        OptionChoice<String>(
          label: 'Preset',
          values: {for (final name in _presets.keys) name: name},
          // No preset is selected once a slider changed the look.
          selected: _preset ?? '',
          onChanged: (value) {
            setState(() {
              _preset = value;
              _look = _presets[value]!;
            });
            _apply();
          },
        ),
        const OptionHeading('Sky and fog'),
        OptionSlider(
          label: 'Sky horizon blend',
          value: _look.skyHorizonBlend,
          min: 0,
          max: 1,
          onChanged: (value) => _update(_look.copyWith(skyHorizonBlend: value)),
        ),
        OptionSlider(
          label: 'Horizon fog blend',
          value: _look.horizonFogBlend,
          min: 0,
          max: 1,
          onChanged: (value) => _update(_look.copyWith(horizonFogBlend: value)),
        ),
        OptionSlider(
          label: 'Fog ground blend',
          value: _look.fogGroundBlend,
          min: 0,
          max: 1,
          onChanged: (value) => _update(_look.copyWith(fogGroundBlend: value)),
        ),
        const OptionHeading('Light'),
        OptionSlider(
          label: 'Azimuth',
          value: _look.azimuth,
          min: 0,
          max: 360,
          format: (value) => '${value.round()}°',
          onChanged: (value) => _update(_look.copyWith(azimuth: value)),
        ),
        OptionSlider(
          label: 'Polar angle',
          value: _look.polar,
          min: 0,
          max: 90,
          format: (value) => '${value.round()}°',
          onChanged: (value) => _update(_look.copyWith(polar: value)),
        ),
        OptionSlider(
          label: 'Intensity',
          value: _look.intensity,
          min: 0,
          max: 1,
          onChanged: (value) => _update(_look.copyWith(intensity: value)),
        ),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          maxPitch: .fixed(85),
          bearingLimit: .free(),
          // Hong Kong from above Victoria Harbour, the hills of Kowloon
          // and the sky behind it.
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 114.165, lat: 22.29),
            zoom: 14.4,
            pitch: 76,
            bearing: -20,
          ),
        ),
        onStyleLoaded: _onStyleLoaded,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _onStyleLoaded(StyleController style) async {
    await style.sources.add(ExampleData.terrain());
    style
      ..setTerrain(const StyleTerrain(sourceId: 'terrain'))
      ..light.anchor = const .literal(.map);
    _style = style;
    _apply(transition: false);
  }

  /// Shows [look] after a slider moved: the sliders show it, and the style
  /// applies it right away.
  void _update(_Look look) {
    setState(() {
      _preset = null;
      _look = look;
    });
    _apply(transition: false);
  }

  /// Sets every property of the sky and the light.
  void _apply({bool transition = true}) {
    final style = _style;
    if (style == null) return;
    final look = _look;
    final duration = StyleTransition(
      duration: transition ? const Duration(seconds: 1) : Duration.zero,
    );
    style
      ..sky.skyColorTransition = duration
      ..sky.horizonColorTransition = duration
      ..sky.fogColorTransition = duration
      ..light.colorTransition = duration
      ..sky.skyColor = .literal(look.sky)
      ..sky.horizonColor = .literal(look.horizon)
      ..sky.fogColor = .literal(look.fog)
      ..sky.skyHorizonBlend = .literal(look.skyHorizonBlend)
      ..sky.horizonFogBlend = .literal(look.horizonFogBlend)
      ..sky.fogGroundBlend = .literal(look.fogGroundBlend)
      ..light.color = .literal(look.light)
      ..light.position = .literal([1.15, look.azimuth, look.polar])
      ..light.intensity = .literal(look.intensity);
  }
}
