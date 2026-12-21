import 'dart:async';
import 'dart:math';

import 'package:geolocator/geolocator.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:maplibre_geolocator/maplibre_geolocator.dart';
import 'package:material_ui/material_ui.dart';

/// Shows the location of the device, or a simulated walk, and follows it.
@immutable
class UserLocationPage extends StatefulWidget {
  const UserLocationPage({super.key});

  @override
  State<UserLocationPage> createState() => _UserLocationPageState();
}

class _UserLocationPageState extends State<UserLocationPage> {
  /// The user locations, once the location permission was granted.
  Stream<UserLocation>? _locations;
  UserLocationTracking _tracking = UserLocationTracking.position;
  var _simulated = false;
  var _offset = 0.5;
  String? _status;

  @override
  void initState() {
    super.initState();
    unawaited(_useDevice());
  }

  /// Asks for the location permission. On Windows, geolocator gets no
  /// positions until the app asked, and permission_handler does not ask there.
  Future<void> _useDevice() async {
    String? error;
    if (!await Geolocator.isLocationServiceEnabled()) {
      error = 'The location services are turned off.';
    } else {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        error = 'The location permission was denied.';
      }
    }
    if (!mounted || _simulated) return;
    setState(() {
      _status = error;
      _locations = error != null
          ? null
          : geolocatorUserLocations().handleError((Object error) {
              if (mounted) setState(() => _status = '$error');
            });
    });
  }

  /// A walk around Nyhavn in Copenhagen, one location a second.
  static Stream<UserLocation> _simulatedWalk() =>
      Stream.periodic(const Duration(seconds: 1), (tick) {
        final angle = tick / 30 * 2 * pi;
        return UserLocation(
          position: Geographic(
            lon: 12.59 + 0.004 * cos(angle),
            lat: 55.68 + 0.0023 * sin(angle),
          ),
          accuracy: 15,
          // Walking counterclockwise, the heading is 90° behind the angle.
          heading: (360 - angle * 180 / pi) % 360,
          timestamp: DateTime.now(),
        );
      });

  @override
  Widget build(BuildContext context) {
    final locations = _locations;
    return ExampleScaffold(
      info: const Text(
        'UserLocationLayer draws the location, its accuracy and heading, and '
        'moves the camera with it while tracking. maplibre_geolocator turns '
        'the positions of geolocator into user locations. Moving the map '
        'stops the tracking.',
      ),
      options: [
        OptionSwitch(
          label: 'Simulated walk',
          subtitle: 'Instead of the location of the device',
          value: _simulated,
          onChanged: (value) {
            setState(() {
              _simulated = value;
              _status = null;
              _locations = value ? _simulatedWalk() : null;
            });
            if (!value) unawaited(_useDevice());
          },
        ),
        OptionChoice<UserLocationTracking>(
          label: 'Tracking',
          values: const {
            UserLocationTracking.none: 'Off',
            UserLocationTracking.position: 'Position',
            UserLocationTracking.positionAndHeading: 'Heading',
          },
          selected: _tracking,
          onChanged: (value) => setState(() => _tracking = value),
        ),
        OptionSlider(
          label: 'Location on the screen',
          value: _offset,
          min: 0,
          max: 0.8,
          format: (value) => value == 0 ? 'Center' : 'Lower by $value',
          onChanged: (value) => setState(() => _offset = value),
        ),
        if (_status case final status?) OptionStatus(status),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(zoom: 1),
        ),
        children: [
          if (locations != null)
            UserLocationLayer(
              // A new stream needs a new layer.
              key: ValueKey(locations),
              locations: locations,
              tracking: _tracking,
              trackingZoom: 16,
              // Shows more of the map ahead.
              trackingAlignment: Alignment(0, _offset),
              onTrackingChanged: (tracking) =>
                  setState(() => _tracking = tracking),
            ),
          MapControlButtons(
            tracking: _tracking,
            // Cycles through the tracking modes.
            onTrackingPressed: () => setState(
              () => _tracking = switch (_tracking) {
                UserLocationTracking.none => UserLocationTracking.position,
                UserLocationTracking.position =>
                  UserLocationTracking.positionAndHeading,
                UserLocationTracking.positionAndHeading =>
                  UserLocationTracking.none,
              },
            ),
          ),
          const SourceAttribution(),
        ],
      ),
    );
  }
}
