import 'package:flutter/widgets.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre/src/ui/map_button.dart';

/// Display a zoom-in and zoom-out button to the [MapLibreMap] by using it in
/// [MapLibreMap.children], and optional buttons for the user location, a
/// globe, the terrain and fullscreen. The app keeps the state of each
/// optional button and changes the map when it is pressed; a toggle that is
/// on swaps its colors.
///
/// This widget is purposefully kept simple. If you need to change the design
/// or behavior of the zoom buttons a lot, prefer to copy this class into your
/// app and adjust it according to your needs.
///
/// {@category UI}
@immutable
class MapControlButtons extends StatelessWidget {
  /// Display a zoom-in and zoom-out button to the [MapLibreMap] by using it in
  /// [MapLibreMap.children].
  const MapControlButtons({
    super.key,
    this.padding = const EdgeInsets.symmetric(vertical: 50, horizontal: 12),
    this.alignment = Alignment.bottomRight,
    this.tracking,
    this.onTrackingPressed,
    this.fullscreen = false,
    this.onFullscreenPressed,
    this.globe = false,
    this.onGlobePressed,
    this.terrain,
    this.onTerrainPressed,
    this.backgroundColor = MapButton.defaultBackgroundColor,
    this.iconColor = MapButton.defaultIconColor,
  });

  /// The padding.
  final EdgeInsets padding;

  /// The alignment of the buttons.
  final Alignment alignment;

  /// The tracking of the [UserLocationLayer], which the location button
  /// shows.
  final UserLocationTracking? tracking;

  /// Called when the location button is pressed, usually to start tracking
  /// the user location with a [UserLocationLayer]. The button shows only
  /// when this is set.
  final VoidCallback? onTrackingPressed;

  /// Whether the map fills the screen, which the fullscreen button shows as
  /// its on state.
  final bool fullscreen;

  /// Called when the fullscreen button is pressed, usually to show the map
  /// on the whole screen or to leave it, for example by pushing a route
  /// with only the map. The button shows only when this is set.
  final VoidCallback? onFullscreenPressed;

  /// Whether the map shows a globe, which the globe button shows as its on
  /// state.
  final bool globe;

  /// Called when the projection button is pressed, usually to switch
  /// between a globe and a flat map with `StyleController.setProjection`.
  /// The button shows only when this is set.
  final VoidCallback? onGlobePressed;

  /// Whether the map shows the heights of its terrain, which the terrain
  /// button shows as its on state. Defaults to whether the style has a
  /// terrain.
  final bool? terrain;

  /// Called when the terrain button is pressed, usually to set or remove
  /// the terrain with `StyleController.setTerrain`. The button shows only
  /// when this is set.
  final VoidCallback? onTerrainPressed;

  /// The background color of the buttons. Defaults to white.
  final Color backgroundColor;

  /// The color of the icons. Defaults to dark grey.
  final Color iconColor;

  static const _zoomAnimation = CameraAnimation.ease(
    duration: Duration(milliseconds: 200),
  );

  @override
  Widget build(BuildContext context) {
    final controller = MapController.maybeOf(context);
    if (controller == null) return const SizedBox.shrink();

    return MapAlignItem(
      alignment: alignment,
      padding: padding,
      child: Column(
        spacing: 8,
        mainAxisSize: MainAxisSize.min,
        children: [
          MapButton(
            backgroundColor: backgroundColor,
            iconColor: iconColor,
            icon: MapButtonIcon.zoomIn,
            label: 'Zoom in',
            onPressed: () => controller.animateCamera(
              CameraUpdate.position(zoom: controller.getCamera().zoom + 1),
              animation: _zoomAnimation,
            ),
          ),
          MapButton(
            backgroundColor: backgroundColor,
            iconColor: iconColor,
            icon: MapButtonIcon.zoomOut,
            label: 'Zoom out',
            onPressed: () => controller.animateCamera(
              CameraUpdate.position(zoom: controller.getCamera().zoom - 1),
              animation: _zoomAnimation,
            ),
          ),
          if (onTrackingPressed case final VoidCallback onPressed)
            MapButton(
              backgroundColor: backgroundColor,
              iconColor: iconColor,
              icon: switch (tracking) {
                UserLocationTracking.position => MapButtonIcon.location,
                UserLocationTracking.positionAndHeading =>
                  MapButtonIcon.locationAndHeading,
                UserLocationTracking.none || null => MapButtonIcon.locationOff,
              },
              label: 'Track location',
              onPressed: onPressed,
            ),
          if (onGlobePressed case final VoidCallback onPressed)
            MapButton(
              backgroundColor: backgroundColor,
              iconColor: iconColor,
              icon: MapButtonIcon.globe,
              active: globe,
              label: 'Globe',
              onPressed: onPressed,
            ),
          if (onTerrainPressed case final VoidCallback onPressed)
            MapButton(
              backgroundColor: backgroundColor,
              iconColor: iconColor,
              icon: MapButtonIcon.terrain,
              active:
                  terrain ?? StyleController.maybeOf(context)?.terrain != null,
              label: 'Terrain',
              onPressed: onPressed,
            ),
          if (onFullscreenPressed case final VoidCallback onPressed)
            MapButton(
              backgroundColor: backgroundColor,
              iconColor: iconColor,
              // The icon shows what a press does, as in most apps.
              icon: fullscreen
                  ? MapButtonIcon.fullscreenExit
                  : MapButtonIcon.fullscreen,
              active: fullscreen,
              label: 'Fullscreen',
              onPressed: onPressed,
            ),
        ],
      ),
    );
  }
}
