import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// A stop of a showcase tour: where the camera goes and what to look at.
@immutable
class Scene {
  const Scene({
    required this.title,
    required this.caption,
    required this.camera,
    this.animation = const CameraAnimation.fly(duration: Duration(seconds: 5)),
    this.hold = const Duration(seconds: 12),
  });

  final String title;

  /// One or two sentences on what the scene shows.
  final String caption;

  /// Where the camera goes.
  final CameraUpdate camera;

  /// How the camera gets there from the scene before.
  final CameraAnimation animation;

  /// How long a tour shows the scene, its camera flight included.
  final Duration hold;
}

/// A showcase: a map that the showcase page and the kiosk share, and its
/// tour of [scenes].
@immutable
class Showcase {
  const Showcase({
    required this.id,
    required this.title,
    required this.description,
    required this.scenes,
    required this.map,
  });

  /// The id in the kiosk's `showcase` parameter.
  final String id;

  final String title;
  final String description;
  final List<Scene> scenes;

  /// Builds the map showing scene number `scene` of [scenes]. `revision`
  /// changes whenever a scene is shown again, see [ShowcaseMap.revision].
  final ShowcaseMap Function(int scene, int revision) map;
}

/// The map of a [Showcase]. It flies to [scenes] item [scene] whenever
/// [scene] or [revision] changes.
abstract class ShowcaseMap extends StatefulWidget {
  const ShowcaseMap({required this.scene, required this.revision, super.key});

  /// The index of the scene in [scenes] that the map shows.
  final int scene;

  /// Changes each time a scene is picked or the tour moves on, so that
  /// picking the scene that shows flies the camera back to it.
  final int revision;

  List<Scene> get scenes;

  /// The camera of the first scene the map shows, for
  /// [MapOptions.initCamera].
  CameraUpdate get initCamera => scenes[scene].camera;
}

/// Flies the camera of a [ShowcaseMap] to its scene.
///
/// Pass [onMapCreated] to [MapLibreMap.onMapCreated].
mixin SceneCamera<T extends ShowcaseMap> on State<T> {
  MapController? controller;

  MapCreatedCallback get onMapCreated =>
      (controller) => this.controller = controller;

  @override
  void didUpdateWidget(T oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scene != widget.scene ||
        oldWidget.revision != widget.revision) {
      final scene = widget.scenes[widget.scene];
      controller?.animateCamera(scene.camera, animation: scene.animation);
      onScene(widget.scene);
    }
  }

  /// Called when the map changes to scene [index], after its camera
  /// started to move.
  void onScene(int index) {}
}

/// The gestures of the [ShowcaseMap]s below it, e.g. cooperative gestures
/// in the kiosk on the docs home page, so that the page scrolls there.
class ShowcaseGestures extends InheritedWidget {
  const ShowcaseGestures({
    required this.gestures,
    required super.child,
    super.key,
  });

  final MapGestures gestures;

  /// The gestures for a showcase map at [context]: every gesture without a
  /// [ShowcaseGestures] above it.
  static MapGestures of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ShowcaseGestures>()
          ?.gestures ??
      const MapGestures();

  @override
  bool updateShouldNotify(ShowcaseGestures oldWidget) =>
      gestures != oldWidget.gestures;
}

/// The space that the page keeps for its own buttons over a showcase map,
/// e.g. the menu button of the home page, so that the cards of a showcase
/// don't sit below them.
class ShowcaseInset extends InheritedWidget {
  const ShowcaseInset({required this.top, required super.child, super.key});

  /// The space at the top left.
  final double top;

  /// The space at [context]: none without a [ShowcaseInset] above it.
  static double topOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShowcaseInset>()?.top ?? 0;

  @override
  bool updateShouldNotify(ShowcaseInset oldWidget) => top != oldWidget.top;
}
