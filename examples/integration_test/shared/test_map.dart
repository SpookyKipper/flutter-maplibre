import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

/// A style without any network resources, so a map renders offline.
final String offlineStyle = jsonEncode({
  'version': 8,
  'sources': <String, Object>{},
  'layers': [
    {
      'id': 'background',
      'type': 'background',
      'paint': {'background-color': '#dddddd'},
    },
  ],
});

/// Options of a map at [center] that renders without the network.
MapOptions offlineOptions({
  Geographic center = const Geographic(lon: 0, lat: 0),
  double zoom = 4,
  double bearing = 0,
  double pitch = 0,
  double roll = 0,
  double minZoom = 0,
  double maxZoom = 22,
  // Free, so that the tests can turn and tilt the map at every zoom level.
  PitchLimit maxPitch = const .fixed(60),
  BearingLimit bearingLimit = const .free(),
  bool centerClampedToGround = true,
  MapGestures gestures = const MapGestures(),
  MapMovements movements = const MapMovements(),
  EdgeInsets padding = EdgeInsets.zero,
  PaddingKeep paddingKeep = PaddingKeep.center,
  CameraProjection cameraProjection = const CameraProjection.perspective(),
  CameraMomentum momentum = const CameraMomentum(),
  NorthOrientation northOrientation = NorthOrientation.up,
  CameraAnimationEase? boundsAnimation,
}) => MapOptions(
  style: MapStyle.json(offlineStyle),
  minZoom: minZoom,
  maxZoom: maxZoom,
  maxPitch: maxPitch,
  bearingLimit: bearingLimit,
  centerClampedToGround: centerClampedToGround,
  gestures: gestures,
  movements: movements,
  padding: padding,
  paddingKeep: paddingKeep,
  cameraProjection: cameraProjection,
  momentum: momentum,
  northOrientation: northOrientation,
  boundsAnimation: boundsAnimation,
  initCamera: CameraUpdate.position(
    center: center,
    zoom: zoom,
    bearing: bearing,
    pitch: pitch,
    roll: roll,
  ),
);

/// A lifecycle callback of [MapLibreMap] that a [TestMap] recorded.
enum MapLifecycle {
  /// [MapLibreMap.onMapCreated].
  created,

  /// [MapLibreMap.onStyleLoaded].
  styleLoaded,
}

/// The default timeout of the `waitFor…` helpers.
const Duration defaultTimeout = Duration(seconds: 15);

/// How long the tests named "(network)" wait for remote resources, such as
/// the style in [pumpMap].
const Duration networkTimeout = Duration(seconds: 45);

/// How long [pumpMap] waits for the first map of an app launch, which also
/// starts the runtime and the GPU device, and on a CI simulator that is
/// still settling after its boot sometimes takes longer than
/// [defaultTimeout].
const Duration _firstMapTimeout = Duration(seconds: 60);

/// Whether [pumpMap] showed a map in this app launch.
var _shownMap = false;

/// A map shown by [pumpMap], with its controller, style and every event it
/// reported.
class TestMap {
  TestMap._(
    this.tester,
    this.controller,
    this.events,
    this.lifecycle,
    this._app,
    this._options,
    this._camera,
  );

  final WidgetTester tester;
  final MapController controller;

  /// The events of the callbacks that [MapApp] sets.
  final List<MapEvent> events;

  /// The [MapLibreMap.onMapCreated] and [MapLibreMap.onStyleLoaded] calls, in
  /// order.
  final List<MapLifecycle> lifecycle;
  final MapApp Function(MapOptions options, CameraPosition? camera) _app;
  MapOptions _options;
  CameraPosition? _camera;

  /// Shows the map with new [options], keeping its callbacks and layers.
  Future<void> setOptions(MapOptions options) async {
    _options = options;
    await tester.pumpWidget(_app(options, _camera));
  }

  /// Shows the map with a new [MapLibreMap.camera], keeping the rest.
  Future<void> setCamera(CameraPosition? camera) async {
    _camera = camera;
    await tester.pumpWidget(_app(_options, camera));
  }

  /// The style of the map, replaced whenever a style loads.
  StyleController get style => controller.style!;

  Finder get finder => find.byType(MapLibreMap);

  /// The size of the map in logical pixels.
  Size get size => tester.getSize(finder);

  /// The center of the map in map coordinates.
  Offset get center => size.center(Offset.zero);

  /// Converts a point of the map to a global position, for gestures.
  Offset toGlobal(Offset local) => tester.getTopLeft(finder) + local;

  /// Pumps frames until [condition] holds, and fails after [timeout] with
  /// the message that [reason] returns then.
  Future<void> pumpUntil(
    bool Function() condition, {
    required String Function() reason,
    Duration timeout = defaultTimeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (!condition()) {
      if (DateTime.now().isAfter(deadline)) fail('Timed out: ${reason()}');
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// Pumps frames until [future] completes, and fails after [timeout].
  Future<T> pumpFuture<T>(
    Future<T> future, {
    required String reason,
    Duration timeout = defaultTimeout,
  }) async {
    var done = false;
    late T result;
    Object? error;
    StackTrace? stackTrace;
    unawaited(
      future
          .then(
            (value) => result = value,
            onError: (Object e, StackTrace s) {
              error = e;
              stackTrace = s;
            },
          )
          .whenComplete(() => done = true),
    );
    await pumpUntil(() => done, reason: () => reason, timeout: timeout);
    if (error case final Object error) {
      Error.throwWithStackTrace(error, stackTrace!);
    }
    return result;
  }

  /// Waits for an event of type [T] that arrives after [since] events, and
  /// that matches [where].
  Future<T> waitForEvent<T extends MapEvent>({
    int since = 0,
    bool Function(T event)? where,
    Duration timeout = defaultTimeout,
  }) async {
    T? match() => events
        .skip(since)
        .whereType<T>()
        .where((event) => where?.call(event) ?? true)
        .firstOrNull;
    await pumpUntil(
      () => match() != null,
      reason: () => 'waiting for $T, got ${events.skip(since).toList()}',
      timeout: timeout,
    );
    return match()!;
  }

  /// The number of styles that loaded.
  int get styleLoads =>
      lifecycle.where((entry) => entry == MapLifecycle.styleLoaded).length;

  /// Waits until a style loads after [since] style loads.
  Future<void> waitForStyleLoad({
    required int since,
    Duration timeout = defaultTimeout,
  }) => pumpUntil(
    () => styleLoads > since,
    reason: () => 'waiting for a style load, got $lifecycle',
    timeout: timeout,
  );

  /// Waits until the camera matches [matches], and returns it.
  Future<CameraPosition> waitForCamera(
    bool Function(CameraPosition camera) matches, {
    Duration timeout = defaultTimeout,
  }) async {
    await pumpUntil(
      () => matches(controller.getCamera()),
      reason: () => 'camera never matched, last: ${controller.getCamera()}',
      timeout: timeout,
    );
    return controller.getCamera();
  }

  /// Waits until the frame on screen shows a camera that [matches]. Screen
  /// locations and [MapController.camera] follow that frame.
  Future<void> waitForFrame(
    bool Function(CameraPosition camera) matches, {
    Duration timeout = defaultTimeout,
  }) async {
    await pumpUntil(
      () => controller.camera != null && matches(controller.camera!),
      reason: () => 'frame never matched, last: ${controller.camera}',
      timeout: timeout,
    );
    await tester.pump();
  }

  /// Waits until the frame on screen shows the latest camera, which screen
  /// locations then follow.
  Future<void> waitForLatestFrame({Duration timeout = defaultTimeout}) =>
      waitForFrame((shown) {
        final latest = controller.getCamera();
        return (shown.center.lon - latest.center.lon).abs() < 1e-9 &&
            (shown.center.lat - latest.center.lat).abs() < 1e-9 &&
            (shown.zoom - latest.zoom).abs() < 1e-9 &&
            (shown.bearing - latest.bearing).abs() < 1e-9 &&
            (shown.pitch - latest.pitch).abs() < 1e-9 &&
            (shown.roll - latest.roll).abs() < 1e-9 &&
            shown.focus == latest.focus &&
            (shown.fieldOfView - latest.fieldOfView).abs() < 1e-9 &&
            (shown.centerAltitude - latest.centerAltitude).abs() < 1e-9;
      }, timeout: timeout);

  /// The RGBA color of the pixel at the center of the map, as Flutter paints
  /// it on screen, or on web as the map last rendered it.
  Future<List<int>> pixelAtCenter() => pixelAt(Alignment.center);

  /// The RGBA color of the pixel at [alignment] in the map, as Flutter paints
  /// it on screen, or on web, where the map is not in Flutter's layer tree,
  /// as the map last rendered it.
  Future<List<int>> pixelAt(Alignment alignment) async {
    if (kIsWeb) return _renderedPixelAt(alignment);
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    // The root layer scales by the device pixel ratio, so the image is in
    // physical pixels.
    final rect = tester.getRect(finder);
    final point =
        alignment.withinRect(rect.deflate(1)) * tester.view.devicePixelRatio;
    final bytes = await tester.runAsync(() async {
      final image = await layer.toImage(point & const Size(1, 1));
      final data = await image.toByteData();
      image.dispose();
      return data!;
    });
    return Uint8List.sublistView(bytes!).toList();
  }

  Future<List<int>> _renderedPixelAt(Alignment alignment) async {
    final png = await pumpFuture(
      controller.takeSnapshot(pixelRatio: 1),
      reason: 'capturing the map',
    );
    if (png == null) return const [0, 0, 0, 0];
    final bytes = await tester.runAsync(() async {
      final image = await decodeImageFromList(png);
      final size = Size(image.width.toDouble(), image.height.toDouble());
      final point = alignment.withinRect((Offset.zero & size).deflate(1));
      final data = await image.toByteData();
      final index = (point.dy.floor() * image.width + point.dx.floor()) * 4;
      image.dispose();
      return Uint8List.sublistView(data!, index, index + 4);
    });
    return bytes!.toList();
  }

  /// Waits until the center of the map shows the color [name], whose RGB
  /// [channel] is bright and whose other channels are dark.
  Future<void> waitForColorAtCenter(
    String name,
    int channel, {
    Duration timeout = defaultTimeout,
  }) => waitForColorAt(Alignment.center, name, channel, timeout: timeout);

  /// Waits until [alignment] in the map shows the color [name], whose RGB
  /// [channel] is bright and whose other channels are dark.
  Future<void> waitForColorAt(
    Alignment alignment,
    String name,
    int channel, {
    Duration timeout = defaultTimeout,
  }) async {
    bool shown(List<int> pixel) => Iterable.generate(
      3,
      (i) => i == channel ? pixel[i] >= 200 : pixel[i] <= 50,
    ).every((ok) => ok);
    final deadline = DateTime.now().add(timeout);
    var pixel = await pixelAt(alignment);
    while (!shown(pixel)) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The map never showed $name at $alignment, last: $pixel');
      }
      await tester.pump(const Duration(milliseconds: 100));
      pixel = await pixelAt(alignment);
    }
  }

  /// Waits until a feature query at [point] finds what [matches] accepts.
  /// Rendering is asynchronous, so a feature appears a few frames after its
  /// source or layer was added.
  Future<List<RenderedFeature>> waitForFeatures(
    Offset point,
    bool Function(List<RenderedFeature> features) matches, {
    List<String>? layerIds,
    Duration timeout = defaultTimeout,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (true) {
      final features = await controller.queryRenderedFeatures(
        .point(point),
        layerIds: layerIds,
      );
      if (matches(features)) return features;
      if (DateTime.now().isAfter(deadline)) {
        fail('Features at $point never matched, last: $features');
      }
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// Shows a [MapLibreMap] with [options] and waits until its style has
/// loaded, for up to [timeout], such as [networkTimeout] for a style from
/// the network.
Future<TestMap> pumpMap(
  WidgetTester tester, {
  MapOptions? options,
  List<Layer> layers = const [],
  List<Widget> children = const [],
  bool paused = false,
  CameraPosition? camera,
  StyleImageResolver? resolveStyleImage,
  MapEventCallback<MapEventRenderFrame>? onRenderFrame,
  void Function(MapEvent event)? onEvent,
  Duration timeout = defaultTimeout,
}) async {
  // The first map of a launch waits at least _firstMapTimeout in each step.
  final wait = !_shownMap && timeout < _firstMapTimeout
      ? _firstMapTimeout
      : timeout;
  final events = <MapEvent>[];
  final lifecycle = <MapLifecycle>[];
  final controller = Completer<MapController>();
  final style = Completer<StyleController>();
  MapApp app(MapOptions options, CameraPosition? camera) => MapApp(
    options: options,
    camera: camera,
    layers: layers,
    onMapCreated: (controller_) {
      lifecycle.add(MapLifecycle.created);
      controller.complete(controller_);
    },
    onStyleLoaded: (style_) {
      lifecycle.add(MapLifecycle.styleLoaded);
      if (!style.isCompleted) style.complete(style_);
    },
    onEvent: (event) {
      events.add(event);
      onEvent?.call(event);
    },
    onRenderFrame: onRenderFrame,
    resolveStyleImage: resolveStyleImage,
    paused: paused,
    children: children,
  );
  final initialOptions = options ?? offlineOptions();
  await tester.pumpWidget(app(initialOptions, camera));
  // On web, the first map waits for the runtime to load, and is created
  // in a later frame.
  final deadline = DateTime.now().add(wait);
  while (!controller.isCompleted) {
    if (DateTime.now().isAfter(deadline)) {
      fail('Timed out: waiting for the map to be created');
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  final map = TestMap._(
    tester,
    await controller.future,
    events,
    lifecycle,
    app,
    initialOptions,
    camera,
  );
  await style.future.timeout(wait);
  // Let the first frame reach Flutter, so projections follow the camera.
  await map.pumpUntil(
    () => map.controller.camera != null,
    reason: () => 'waiting for the first frame',
    timeout: wait,
  );
  _shownMap = true;
  // Rebuild the widgets over the map with that camera.
  await tester.pump();
  return map;
}

/// The app that [pumpMap] shows: a full-screen map.
///
/// [onEvent] receives the events of every callback except the ones of each
/// frame, tile, glyph and sprite.
class MapApp extends StatelessWidget {
  const MapApp({
    required this.options,
    this.camera,
    this.layers = const [],
    this.onMapCreated,
    this.onStyleLoaded,
    this.onEvent,
    this.onRenderFrame,
    this.resolveStyleImage,
    this.children = const [],
    this.paused = false,
    super.key,
  });

  final MapOptions options;
  final CameraPosition? camera;
  final List<Layer> layers;
  final MapCreatedCallback? onMapCreated;
  final StyleLoadedCallback? onStyleLoaded;
  final void Function(MapEvent event)? onEvent;
  final MapEventCallback<MapEventRenderFrame>? onRenderFrame;
  final StyleImageResolver? resolveStyleImage;
  final List<Widget> children;
  final bool paused;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: switch (camera) {
        null => MapLibreMap(
          options: options,
          layers: layers,
          onMapCreated: onMapCreated,
          onStyleLoaded: onStyleLoaded,
          onClick: onEvent,
          onDoubleClick: onEvent,
          onSecondaryClick: onEvent,
          onLongClick: onEvent,
          onDragStart: onEvent,
          onDrag: onEvent,
          onDragEnd: onEvent,
          onPointerMove: onEvent,
          onPointerLeave: onEvent,
          onCameraMoveStart: onEvent,
          onCameraMove: onEvent,
          onCameraMoveEnd: onEvent,
          onIdle: onEvent,
          onError: onEvent,
          onStyleImageMissing: onEvent,
          resolveStyleImage: resolveStyleImage,
          onLoadingStarted: onEvent,
          onLoadingFinished: onEvent,
          onSourceChanged: onEvent,
          onCameraNotch: onEvent,
          onRenderingChanged: onEvent,
          onResize: onEvent,
          onRenderFrame: onRenderFrame,
          paused: paused,
          children: children,
        ),
        final camera => MapLibreMap.withCamera(
          camera: camera,
          options: options,
          layers: layers,
          onMapCreated: onMapCreated,
          onStyleLoaded: onStyleLoaded,
          onClick: onEvent,
          onDoubleClick: onEvent,
          onSecondaryClick: onEvent,
          onLongClick: onEvent,
          onDragStart: onEvent,
          onDrag: onEvent,
          onDragEnd: onEvent,
          onPointerMove: onEvent,
          onPointerLeave: onEvent,
          onCameraMoveStart: onEvent,
          onCameraMove: onEvent,
          onCameraMoveEnd: onEvent,
          onIdle: onEvent,
          onError: onEvent,
          onStyleImageMissing: onEvent,
          resolveStyleImage: resolveStyleImage,
          onLoadingStarted: onEvent,
          onLoadingFinished: onEvent,
          onSourceChanged: onEvent,
          onCameraNotch: onEvent,
          onRenderingChanged: onEvent,
          onResize: onEvent,
          onRenderFrame: onRenderFrame,
          paused: paused,
          children: children,
        ),
      },
    ),
  );
}

/// Adds the GeoJSON source `clustered`, whose three points at the center of
/// [map] at zoom 10 form one cluster, and the circle layer `clusters`, and
/// returns the cluster's id once the map draws it.
Future<int> addCluster(TestMap map) async {
  await map.style.sources.add(
    GeoJsonSource.data(
      id: 'clustered',
      data: featureCollection([
        for (var i = 0; i < 3; i++)
          Feature(geometry: Point(Geographic(lon: i * 0.001, lat: 0))),
      ]),
      cluster: const GeoJsonCluster(),
    ),
  );
  await map.style.layers.add(
    CircleStyleLayer(id: 'clusters', sourceId: 'clustered'),
  );
  final features = await map.waitForFeatures(
    map.center,
    (features) => features.any((f) => f.properties['cluster'] == true),
    layerIds: ['clusters'],
  );
  final cluster = features.firstWhere((f) => f.properties['cluster'] == true);
  return (cluster.properties['cluster_id']! as num).toInt();
}

/// GeoJSON data of a feature collection of [features].
GeoJsonData featureCollection(List<Feature> features) =>
    .featureCollection(FeatureCollection(features));

/// The ID of [feature] as text. Web and native report numeric IDs as numbers
/// or as text.
String? idOf(RenderedFeature feature) => feature.id?.toString();
