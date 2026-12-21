import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Turns movements and gestures on and off, and limits the camera.
@immutable
class InteractionPage extends StatefulWidget {
  const InteractionPage({super.key});

  @override
  State<InteractionPage> createState() => _InteractionPageState();
}

enum _Bearing { standard, free, locked }

/// The gestures that the chips switch on and off.
enum _Gesture {
  drag('Drag'),
  pinch('Pinch'),
  scrollWheel('Scroll wheel'),
  doubleTap('Double tap'),
  doubleTapDrag('Double tap drag'),
  twoFingerTap('Two finger tap'),
  twoFingerDrag('Two finger drag'),
  secondaryDrag('Secondary drag'),
  boxZoom('Box zoom'),
  keyboard('Keyboard');

  const _Gesture(this.label);

  final String label;
}

/// Europe, for the max bounds.
const _europe = GeoBox(west: -12, south: 35, east: 32, north: 62);

class _InteractionPageState extends State<InteractionPage> {
  MapController? _controller;
  var _movements = const MapMovements();
  Set<_Gesture> _on = _Gesture.values.toSet();
  var _cooperative = false;
  var _rotateThreshold = 25.0;
  var _zoom = const RangeValues(0, 22);
  var _maxPitch = 60.0;
  var _curvedPitch = true;
  _Bearing _bearing = _Bearing.standard;
  var _bounded = false;
  var _roll = 0.0;

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'MapMovements says which camera movements users may make, '
        'MapGestures which gestures make them. The limits keep the camera '
        'within ranges of zoom, pitch, bearing and bounds.',
      ),
      options: [
        OptionButtons(
          children: [
            OutlinedButton(
              onPressed: () => setState(() {
                _movements = const MapMovements.none();
                _on = {};
              }),
              child: const Text('Non-interactive'),
            ),
            OutlinedButton(
              onPressed: () => setState(() {
                _movements = const MapMovements();
                _on = _Gesture.values.toSet();
              }),
              child: const Text('All on'),
            ),
          ],
        ),
        const OptionHeading('Movements'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _chip('Pan', _movements.pan, (v) => _setMovements(pan: v)),
            _chip('Zoom', _movements.zoom, (v) => _setMovements(zoom: v)),
            _chip('Rotate', _movements.rotate, (v) => _setMovements(rotate: v)),
            _chip('Pitch', _movements.pitch, (v) => _setMovements(pitch: v)),
          ],
        ),
        const OptionHeading('Gestures'),
        OptionSwitch(
          label: 'Cooperative',
          subtitle: 'One finger and the plain scroll wheel scroll the page',
          value: _cooperative,
          onChanged: (value) => setState(() => _cooperative = value),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final gesture in _Gesture.values)
              _chip(
                gesture.label,
                _on.contains(gesture),
                (value) => setState(
                  () => value ? _on.add(gesture) : _on.remove(gesture),
                ),
              ),
          ],
        ),
        OptionSlider(
          label: 'Rotate threshold of the pinch',
          value: _rotateThreshold,
          min: 0,
          max: 100,
          divisions: 20,
          format: (value) => '${value.round()} px',
          onChanged: (value) => setState(() => _rotateThreshold = value),
        ),
        const OptionHeading('Limits'),
        OptionRangeSlider(
          label: 'Zoom',
          values: _zoom,
          min: 0,
          max: 22,
          divisions: 22,
          onChanged: (values) => setState(() => _zoom = values),
        ),
        OptionSwitch(
          label: 'Pitch follows the zoom',
          subtitle: 'From 0° at zoom 3 to 60° at zoom 16',
          value: _curvedPitch,
          onChanged: (value) => setState(() => _curvedPitch = value),
        ),
        if (!_curvedPitch)
          OptionSlider(
            label: 'Max pitch',
            value: _maxPitch,
            min: 0,
            max: 85,
            divisions: 17,
            format: (value) => '${value.round()}°',
            onChanged: (value) => setState(() => _maxPitch = value),
          ),
        OptionChoice<_Bearing>(
          label: 'Bearing',
          values: const {
            _Bearing.standard: 'Locked below zoom 5.5',
            _Bearing.free: 'Free',
            _Bearing.locked: 'North up',
          },
          selected: _bearing,
          onChanged: (value) => setState(() => _bearing = value),
        ),
        OptionSwitch(
          label: 'Keep the camera in Europe',
          value: _bounded,
          onChanged: (value) => setState(() => _bounded = value),
        ),
        OptionSlider(
          label: 'Roll',
          value: _roll,
          min: -180,
          max: 180,
          divisions: 72,
          format: (value) => '${value.round()}°',
          onChanged: (value) {
            setState(() => _roll = value);
            _controller?.moveCamera(CameraUpdate.position(roll: value));
          },
        ),
      ],
      body: MapLibreMap(
        options: MapOptions(
          style: ExampleData.liberty,
          movements: _movements,
          gestures: _gestures,
          minZoom: _zoom.start,
          maxZoom: _zoom.end,
          maxPitch: _curvedPitch ? PitchLimit.standard : .fixed(_maxPitch),
          bearingLimit: switch (_bearing) {
            _Bearing.standard => BearingLimit.standard,
            _Bearing.free => const .free(),
            _Bearing.locked => const .locked(),
          },
          maxBounds: _bounded ? _europe : null,
          initCamera: const CameraUpdate.position(
            center: Geographic(lon: 103.85, lat: 1.29),
            zoom: 11,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        children: const [
          MapScalebar(),
          SourceAttribution(),
          MapControlButtons(),
          MapCompass(),
        ],
      ),
    );
  }

  Widget _chip(String label, bool value, ValueChanged<bool> onChanged) =>
      FilterChip(label: Text(label), selected: value, onSelected: onChanged);

  void _setMovements({bool? pan, bool? zoom, bool? rotate, bool? pitch}) =>
      setState(
        () => _movements = MapMovements(
          pan: pan ?? _movements.pan,
          zoom: zoom ?? _movements.zoom,
          rotate: rotate ?? _movements.rotate,
          pitch: pitch ?? _movements.pitch,
        ),
      );

  /// The gestures of the chips, the slider and the mode.
  MapGestures get _gestures {
    T? on<T>(_Gesture gesture, T options) =>
        _on.contains(gesture) ? options : null;
    final drag = on(_Gesture.drag, const DragGesture());
    final pinch = on(
      _Gesture.pinch,
      PinchGesture(rotateThreshold: _rotateThreshold),
    );
    final scrollWheel = on(_Gesture.scrollWheel, const ScrollWheelGesture());
    final doubleTap = on(
      _Gesture.doubleTap,
      const TapZoomGesture(zoomLevels: 1),
    );
    final doubleTapDrag = on(_Gesture.doubleTapDrag, const TapDragGesture());
    final twoFingerTap = on(
      _Gesture.twoFingerTap,
      const TapZoomGesture(zoomLevels: -1),
    );
    final twoFingerDrag = on(
      _Gesture.twoFingerDrag,
      const TwoFingerDragGesture(),
    );
    final secondaryDrag = on(
      _Gesture.secondaryDrag,
      const SecondaryDragGesture(),
    );
    final boxZoom = on(_Gesture.boxZoom, const BoxZoomGesture());
    final keyboard = on(_Gesture.keyboard, const KeyboardGesture());
    return _cooperative
        ? MapGestures.cooperative(
            mouseDrag: drag,
            pinch: pinch,
            scrollWheel: scrollWheel,
            doubleTap: doubleTap,
            doubleTapDrag: doubleTapDrag,
            twoFingerTap: twoFingerTap,
            twoFingerDrag: twoFingerDrag,
            secondaryDrag: secondaryDrag,
            boxZoom: boxZoom,
            keyboard: keyboard,
          )
        : MapGestures(
            drag: drag,
            pinch: pinch,
            scrollWheel: scrollWheel,
            doubleTap: doubleTap,
            doubleTapDrag: doubleTapDrag,
            twoFingerTap: twoFingerTap,
            twoFingerDrag: twoFingerDrag,
            secondaryDrag: secondaryDrag,
            boxZoom: boxZoom,
            keyboard: keyboard,
          );
  }
}
