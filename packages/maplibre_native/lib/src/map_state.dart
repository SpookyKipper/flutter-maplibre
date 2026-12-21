import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/gestures/map_gesture_detector.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/map_renderer.dart'
    if (dart.library.js_interop) 'package:maplibre_native/src/web/map_renderer.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_native/src/style_controller.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// A map of mln-rs, through the C API of maplibre-native-ffi, shown in a
/// Flutter texture, or on web in a canvas that an [HtmlElementView] shows.
class MapLibreMapStateNative extends MapLibreMapState {
  MapRenderer? _renderer;

  /// The events that the map queues, see `MapLibreMapExt.eventMask`.
  mln.RuntimeEventFlag? _eventMask;

  /// The map, from its creation on, before [_renderer] exists.
  mln.MapHandle? _map;
  Future<void>? _creating;
  var _disposed = false;

  @override
  StyleControllerNative? style;

  /// Whether the camera constraints of [MapOptions] wait for the first
  /// style, see [_setUp].
  var _constraintsAfterStyle = false;

  /// The core constrains the whole view to the bounds instead of only the
  /// camera center, see [_applyOptions].
  var _constrainScreen = false;

  /// Whether the core keeps the camera center on the terrain, its default,
  /// see [_applyOptions].
  var _centerClampedToGround = true;

  /// The visible area of [MapOptions.padding] that the map has, see
  /// [_applyOptions].
  EdgeInsets _padding = EdgeInsets.zero;

  /// The [MapOptions.globePanMode] that the map has, see [_applyOptions].
  GlobePanMode _globePanMode = .turntable;

  /// The [MapOptions.northOrientation] that the map has, see
  /// [_applyOptions].
  NorthOrientation _northOrientation = .up;

  /// The [MapOptions.tiles] that the map has, see [_applyOptions].
  TileLoading _tiles = const TileLoading();

  /// The [MapOptions.cameraProjection] that the map has, see
  /// [_applyOptions].
  CameraProjection _cameraProjection = const CameraProjection.perspective();

  /// The [MapOptions.momentum] that the map has, see [_applyOptions].
  CameraMomentum _momentum = const CameraMomentum();

  /// The [MapOptions.elasticity] that the map has, see [_applyOptions].
  CameraElasticity _elasticity = const CameraElasticity();

  /// The [MapOptions.detents] that the map has, see [_applyOptions].
  CameraDetents _detents = const CameraDetents();

  /// The [MapOptions.notches] that the map has, see [_applyOptions].
  CameraNotches _notches = const CameraNotches();

  /// Whether the map got its camera limits, after which it eases into new
  /// ones with [MapOptions.boundsAnimation], see [_applyOptions].
  var _limitsApplied = false;

  /// The [MapOptions.styleTransitionCurve] that the map has, as a
  /// [mln.UnitBezier], which compares by value. See [_applyOptions].
  mln.UnitBezier? _styleTransitionCurve;

  /// The view of the map frame on screen. The map image trails the latest
  /// camera by a frame or two, so [camera] and screen locations follow this
  /// one, and widgets over the map stay on what they mark. Null before the
  /// first frame, when conversions use the map's latest view.
  mln.MapView? _shownView;

  /// The session extent generation of the frame on screen. Screen locations
  /// move with the extent even while the camera stays.
  int? _shownExtentGeneration;

  /// The style's projection in the frame on screen, which moves screen
  /// locations, as a new extent does, while the camera stays.
  mln.ProjectionDefinition? _shownViewProjection;

  /// The viewport of the frame that Flutter shows: a new padding, camera
  /// projection or ground clamping moves screen locations while the camera
  /// stays, see [_onFrameShown].
  mln.MapViewport? _shownViewport;

  /// The terrain of the frame that Flutter shows, see [_onFrameShown].
  StyleTerrain? _shownTerrain;

  /// The camera of the last camera event, to report each change once.
  CameraPosition? _eventCamera;

  var _gestureActive = false;

  /// Ends a running fling as its own move: before a camera change that isn't
  /// part of it, or once the map reports its gesture over.
  void _endFling() {
    if (_gestures.stopFling()) _onCameraIdle();
  }

  /// Ends a running fling and stops the eases of discrete deltas, as their
  /// own move, before a camera change of the app.
  void _endGestureMotion() {
    final steps = _gestures.stopSteps();
    if (_gestures.stopFling() || steps) _onCameraIdle();
  }

  var _cameraMoving = false;

  /// The running camera animation, to jump to its target when the map
  /// pauses and to report whether it was cancelled.
  _CameraAnimationRun? _animation;

  /// Why the camera moves, from the start of the move on.
  CameraChangeReason _moveReason = CameraChangeReason.map;

  /// What the gesture of the current move changed of the camera so far,
  /// see [MapEventCameraMove.movements].
  mln.CameraChangePartFlag _moveParts = mln.CameraChangePartFlag.none;

  /// [_moveParts] as [CameraMovement]s, converted once per change.
  Set<CameraMovement> _movements = const {};

  /// Adds the gesture parts of a camera change [event] to [_moveParts].
  void _addMoveParts(mln.RuntimeEvent event) {
    if (event.payload case mln.RuntimeEventPayloadCameraChange(:final value)
        when !_moveParts.contains(value.parts)) {
      _moveParts = _moveParts | value.parts;
      _movements = Set.unmodifiable(_moveParts.toCameraMovements());
    }
  }

  /// Whether the app is hidden, which puts the renderer to sleep, see
  /// [MapRenderer.setAsleep].
  bool _appHidden = switch (WidgetsBinding.instance.lifecycleState) {
    AppLifecycleState.hidden || AppLifecycleState.paused => true,
    _ => false,
  };

  late final AppLifecycleListener _lifecycle;

  /// Frees the caches of the map's renderer when the system runs low on
  /// memory, see [_reduceMemoryUse].
  late final _memoryPressure = _MemoryPressureObserver(_reduceMemoryUse);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(_memoryPressure);
    _lifecycle = AppLifecycleListener(
      onHide: () {
        _appHidden = true;
        _syncSleep();
      },
      onShow: () {
        _appHidden = false;
        _syncSleep();
      },
    );
  }

  /// Whether the renderer settled asleep, for tests that check that a hidden
  /// app's map sleeps.
  @visibleForTesting
  bool get isAsleep => _renderer?.asleep ?? false;

  /// Sleeps while the app is hidden, see [MapRenderer.setAsleep].
  void _syncSleep() {
    if (_disposed) return;
    _renderer?.setAsleep(asleep: _appHidden);
  }

  /// Has the renderer free the memory that it can rebuild, such as the
  /// tiles that left the view, on a low-memory warning of the system.
  void _reduceMemoryUse() {
    final map = _map;
    if (map == null || _disposed) return;
    unawaited(
      map.reduceMemoryUse().catchError((Object error) {
        logError(MapLogCategory.render, 'reducing memory use failed: $error');
      }),
    );
  }

  /// Why the camera changes next. Runtime events arrive after the change was
  /// submitted, possibly after a short gesture already ended, so the reason
  /// is taken when the change is made.
  CameraChangeReason? _nextChangeReason;

  late final _gestures = _NativeGestures(this);

  @override
  MapGestureDetectorBuilder get gestureDetector =>
      (context, handlers, child) => MapGestureDetector(
        handlers: handlers,
        target: _gestures,
        child: child,
      );

  @override
  Widget buildPlatformWidget(BuildContext context) {
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final extent = mln.LogicalExtent(
          width: constraints.maxWidth.isFinite
              ? constraints.maxWidth.floor().clamp(1, 16384)
              : 256,
          height: constraints.maxHeight.isFinite
              ? constraints.maxHeight.floor().clamp(1, 16384)
              : 256,
          scaleFactor: pixelRatio,
        );
        final renderer = _renderer;
        if (renderer == null) {
          _creating ??= _create(
            extent,
            pixelRatio,
            textLanguage: _textLanguageOf(context),
            assets: DefaultAssetBundle.of(context),
          );
          return switch (options.loadColor) {
            final color? => ColoredBox(color: color),
            null => const SizedBox.expand(),
          };
        }
        if (renderer.extent != extent) {
          renderer.resize(extent);
        }
        renderer.frameRate = _frameRateOf(context);
        final loadColor = options.loadColor;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _map?.discarding.cancelCameraTransitions(),
          child: loadColor != null && !_frameShown
              ? ColoredBox(color: loadColor)
              : renderer.buildView(),
        );
      },
    );
  }

  @override
  Future<Uint8List?> takeSnapshot({double? pixelRatio}) async {
    assert(
      pixelRatio == null || (pixelRatio > 0 && pixelRatio.isFinite),
      'pixelRatio must be finite and > 0',
    );
    if (!mounted) return null;
    return _renderer?.takeSnapshot(
      pixelRatio ?? MediaQuery.devicePixelRatioOf(context),
    );
  }

  /// The most frames per second for the renderer: the refresh rate of the
  /// display, or the lower [MapOptions.maxFrameRate]. On web the renderer
  /// follows the browser's animation frames, so only the cap applies there.
  ///
  /// Read on each build: `View.maybeOf` doesn't rebuild the map when the
  /// rate changes, such as when a window moves to another display, so a new
  /// rate applies from the next build.
  double? _frameRateOf(BuildContext context) {
    if (kIsWeb) return options.maxFrameRate?.toDouble();
    final refreshRate = View.maybeOf(context)?.display.refreshRate ?? 0;
    // Some platforms don't report the rate of their display.
    final displayRate = refreshRate > 0 && refreshRate.isFinite
        ? refreshRate
        : 60.0;
    return switch (options.maxFrameRate) {
      final max? when max < displayRate => max.toDouble(),
      _ => displayRate,
    };
  }

  /// Whether the map showed its first frame, after which it shows its
  /// frames instead of [MapOptions.loadColor].
  var _frameShown = false;

  /// The BCP 47 tag of [MapOptions.textLanguage], or of the app's locale.
  String _textLanguageOf(BuildContext context) {
    final locale =
        options.textLanguage ??
        Localizations.maybeLocaleOf(context) ??
        WidgetsBinding.instance.platformDispatcher.locale;
    return locale.toMln();
  }

  Future<void> _create(
    mln.LogicalExtent extent,
    double pixelRatio, {
    required String textLanguage,
    required AssetBundle assets,
  }) async {
    try {
      final fallbackFontFaces = await options.fallbackFonts.toMln(assets);
      if (_disposed) return;
      // The map takes its options, camera, and style before the session
      // renders, so its first frame shows them.
      final renderer = await MapRenderer.create(
        extent: extent,
        eventMask: _eventMask = effectiveWidget.eventMask,
        localIdeographs: options.localIdeographs,
        fallbackFontFaces: fallbackFontFaces,
        systemFonts: options.systemFonts,
        textLanguage: textLanguage,
        tileCache: options.tiles.cache,
        terrainSkirts: options.terrainSkirts,
        terrainDrapeMemoryLimit: options.terrainDrapeMemoryLimit,
        setUp: _setUp,
        onEvent: _onRuntimeEvent,
        onFrameShown: _onFrameShown,
      );
      if (_disposed) {
        await renderer.dispose();
        return;
      }
      _renderer = renderer
        ..paused = isRenderingPaused
        ..onTextureChanged = () {
          if (mounted) setState(() {});
        };
      _syncSleep();
      setState(() {
        camera = _readCamera();
        isInitialized = true;
      });
      effectiveWidget.onMapCreated?.call(this);
      // Events that arrived meanwhile, such as the style load, follow
      // onMapCreated.
      renderer.start();
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'maplibre_native',
          context: ErrorDescription('while creating the map'),
        ),
      );
    }
  }

  /// Completes with [style] once it is set, and is replaced while another
  /// style loads, see [_styleLoading].
  var _styleReady = Completer<StyleControllerNative>();

  /// Makes [_onStyleImageMissing] wait for the style that loads: until then
  /// [style] is the replaced style, or null.
  void _styleLoading() {
    if (_styleReady.isCompleted) _styleReady = Completer();
  }

  /// The [MapLibreMap.resolveStyleImage] calls in progress, by the
  /// [_styleReady] of their style and the image id.
  final _resolvingImages = <(Object, String), Future<StyleControllerNative?>>{};

  /// Runs [MapLibreMap.resolveStyleImage], then calls
  /// [MapLibreMap.onStyleImageMissing] if the style still lacks the image.
  Future<void> _onStyleImageMissing(String id) async {
    if (effectiveWidget.resolveStyleImage != null) {
      // The runtime may ask again while the image resolves. The first event
      // resolves it and reports it if it is still missing.
      final key = (_styleReady, id);
      if (_resolvingImages.containsKey(key)) return;
      final resolving = _resolvingImages[key] = _resolveStyleImage(id);
      final StyleControllerNative? style;
      try {
        style = await resolving;
      } finally {
        unawaited(_resolvingImages.remove(key));
      }
      // An image of a style that was replaced meanwhile is not reported: the
      // replaced controller no longer has the images of the map.
      bool current() => !_disposed && identical(style, this.style);
      if (style == null || !current()) return;
      if (await style.hasImage(id) || !current()) return;
    }
    effectiveWidget.onStyleImageMissing?.call(
      MapEventStyleImageMissing(id: id),
    );
  }

  /// Waits for the style that loads and runs [MapLibreMap.resolveStyleImage]
  /// on it. Returns the style, or null once the map is disposed.
  Future<StyleControllerNative?> _resolveStyleImage(String id) async {
    final style = await _styleReady.future;
    if (_disposed) return null;
    final resolve = effectiveWidget.resolveStyleImage;
    if (resolve == null) return style;
    try {
      await resolve(style, id);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'maplibre_native',
          context: ErrorDescription('while resolving the style image "$id"'),
        ),
      );
    }
    return style;
  }

  /// Submits the options, initial camera, and style of a new [map].
  Future<void> _setUp(mln.MapHandle map) async {
    _map = map;
    // The callbacks may have changed while the map was being created.
    final eventMask = effectiveWidget.eventMask;
    _eventMask = eventMask;
    // The bearing and pitch limits apply from the start, so that they also
    // limit the camera of the first style. The camera of a new map faces
    // north without pitch, so setting them moves no camera.
    _padding = options.padding;
    _globePanMode = options.globePanMode;
    _northOrientation = options.northOrientation;
    if (isValidTileLoading(options.tiles)) _tiles = options.tiles;
    _momentum = options.momentum;
    _elasticity = options.elasticity;
    _detents = options.detents;
    _notches = options.notches;
    final styleTransitionCurve = _styleTransitionCurve = options
        .styleTransitionCurve
        .toMln();
    if (_isFinite(options.cameraProjection)) {
      _cameraProjection = options.cameraProjection;
    }
    map.discarding.setOptions(
      mln.MapOptions(
        eventMask: eventMask,
        bearingLimit: options.bearingLimit.toMln(),
        maxPitch: options.maxPitch.toMln(),
        padding: _padding.toMln(),
        globePanMode: _globePanMode.toMln(),
        northOrientation: _northOrientation.toMln(),
        prefetchZoomDelta: _tiles.prefetchZoomDelta,
        lodZoomTolerance: _tiles.lodZoomTolerance.clamp(0, double.infinity),
        lodZoomShift: _tiles.lodZoomShift,
        cameraProjection: _cameraProjection.toMln(),
        momentum: _momentum.toMln(),
        elasticity: _elasticity.toMln(),
        detents: _detents.toMln(),
        notches: _notches.toMln(),
        transitionEasing: styleTransitionCurve,
      ),
    );
    final initCamera = initialCamera;
    // Without an initial camera, MapLibre Native moves to the camera of the
    // style once it loads, but only while no camera change happened. Setting
    // camera constraints is one, so they follow the first style.
    _constraintsAfterStyle = initCamera == null;
    // Resolved before the style is submitted: a style that loads before the
    // initial camera arrives moves the map to its own camera, and keeps the
    // parts of it that the initial camera leaves out.
    final camera = initCamera == null ? null : await initCamera.toMlnOn(map);
    await Future.wait([
      if (camera != null) ...[
        _applyOptions(),
        map.updateCamera(mln.CameraUpdate(camera: camera)),
      ],
      _setStyle(options.style),
    ]);
  }

  /// Applies the camera constraints of [MapOptions].
  Future<void> _applyOptions() async {
    final map = _map;
    if (map == null) return;
    final options = this.options;
    final view = _takeViewChanges(options);
    if (_constraintsAfterStyle) {
      if (view != null) map.discarding.setOptions(view);
      return;
    }
    final maxBounds = options.maxBounds;
    // Keeps the whole viewport inside maxBounds, instead of only the camera
    // center. A map without bounds keeps the core's default `heightOnly`.
    final constrainScreen = maxBounds != null;
    final constrainChanged = constrainScreen != _constrainScreen;
    _constrainScreen = constrainScreen;
    // mln-rs eases into new limits only with the animation of the same call,
    // so it goes with every call. The first limits apply at once, so that a
    // new map doesn't ease into them.
    final boundsAnimation = _limitsApplied
        ? options.boundsAnimation.toMlnBoundsAnimation()
        : const mln.AnimationOptions(durationMs: 0);
    _limitsApplied = true;
    await map.setOptions(
      (view ?? const mln.MapOptions()).copyWith(
        constrainMode: constrainChanged
            ? constrainScreen
                  ? mln.ConstrainMode.screen
                  : mln.ConstrainMode.heightOnly
            : null,
        bounds: maxBounds?.toMln(),
        unbounded: maxBounds == null,
        minZoom: options.minZoom,
        maxZoom: options.maxZoom,
        minPitch: options.minPitch,
        maxPitch: options.maxPitch.toMln(),
        bearingLimit: options.bearingLimit.toMln(),
        boundsAnimation: boundsAnimation,
      ),
    );
  }

  /// The options of [options] that aren't camera constraints and changed
  /// since the map got them, or null when none changed. They apply at once,
  /// also before the first style: only a terrain, which comes with a style,
  /// clamps the center, and the visible area, north orientation, globe
  /// panning, projection, tile loading, the gesture feel (momentum,
  /// elasticity, detents, notches) and the style transition curve limit no
  /// camera.
  mln.MapOptions? _takeViewChanges(MapOptions options) {
    final clamped = options.centerClampedToGround;
    final clampedChanged = clamped != _centerClampedToGround;
    _centerClampedToGround = clamped;
    final padding = options.padding;
    final paddingChanged = padding != _padding;
    _padding = padding;
    final globePanMode = options.globePanMode;
    final globePanModeChanged = globePanMode != _globePanMode;
    _globePanMode = globePanMode;
    final northOrientation = options.northOrientation;
    final northOrientationChanged = northOrientation != _northOrientation;
    _northOrientation = northOrientation;
    final tiles = options.tiles;
    // mln-rs rejects the whole call for tile values out of its range, so bad
    // ones keep the tile settings that the map has. The cache is read only
    // when the map is created.
    final tilesChanged =
        (tiles.prefetchZoomDelta != _tiles.prefetchZoomDelta ||
            tiles.lodZoomTolerance != _tiles.lodZoomTolerance ||
            tiles.lodZoomShift != _tiles.lodZoomShift) &&
        isValidTileLoading(tiles);
    if (tilesChanged) _tiles = tiles;
    final projection = options.cameraProjection;
    // mln-rs rejects the whole call for a non-finite height offset, so a
    // bad one keeps the projection that the map has.
    final projectionChanged =
        projection != _cameraProjection && _isFinite(projection);
    if (projectionChanged) _cameraProjection = projection;
    final momentum = options.momentum;
    final momentumChanged = momentum != _momentum;
    _momentum = momentum;
    final elasticity = options.elasticity;
    final elasticityChanged = elasticity != _elasticity;
    _elasticity = elasticity;
    final detents = options.detents;
    final detentsChanged = detents != _detents;
    _detents = detents;
    final notches = options.notches;
    final notchesChanged = notches != _notches;
    _notches = notches;
    final styleTransitionCurve = options.styleTransitionCurve.toMln();
    final styleTransitionCurveChanged =
        styleTransitionCurve != _styleTransitionCurve;
    _styleTransitionCurve = styleTransitionCurve;
    if (!clampedChanged &&
        !paddingChanged &&
        !globePanModeChanged &&
        !northOrientationChanged &&
        !tilesChanged &&
        !projectionChanged &&
        !momentumChanged &&
        !elasticityChanged &&
        !detentsChanged &&
        !notchesChanged &&
        !styleTransitionCurveChanged) {
      return null;
    }
    return mln.MapOptions(
      centerClampedToGround: clampedChanged ? clamped : null,
      padding: paddingChanged ? padding.toMln() : null,
      paddingKeep: paddingChanged ? options.paddingKeep.toMln() : null,
      globePanMode: globePanModeChanged ? globePanMode.toMln() : null,
      northOrientation: northOrientationChanged
          ? northOrientation.toMln()
          : null,
      prefetchZoomDelta: tilesChanged ? tiles.prefetchZoomDelta : null,
      lodZoomTolerance: tilesChanged
          ? tiles.lodZoomTolerance.clamp(0, double.infinity)
          : null,
      lodZoomShift: tilesChanged ? tiles.lodZoomShift : null,
      cameraProjection: projectionChanged ? projection.toMln() : null,
      momentum: momentumChanged ? momentum.toMln() : null,
      elasticity: elasticityChanged ? elasticity.toMln() : null,
      detents: detentsChanged ? detents.toMln() : null,
      notches: notchesChanged ? notches.toMln() : null,
      transitionEasing: styleTransitionCurveChanged
          ? styleTransitionCurve
          : null,
    );
  }

  /// Whether mln-rs takes the live values of [tiles], or logs why not.
  ///
  /// [TileLoading] asserts its ranges, so this only catches bad values in
  /// release builds.
  @visibleForTesting
  static bool isValidTileLoading(TileLoading tiles) {
    final TileLoading(:prefetchZoomDelta, :lodZoomTolerance, :lodZoomShift) =
        tiles;
    if (prefetchZoomDelta >= 0 &&
        prefetchZoomDelta <= 255 &&
        lodZoomTolerance.isFinite &&
        lodZoomShift.isFinite) {
      return true;
    }
    logError(
      MapLogCategory.general,
      'MapOptions.tiles: prefetchZoomDelta $prefetchZoomDelta (0 to 255), '
      'lodZoomTolerance $lodZoomTolerance and lodZoomShift $lodZoomShift '
      '(finite) are out of range, so the map keeps its tile settings',
    );
    return false;
  }

  /// Whether mln-rs takes [projection], or logs why not.
  static bool _isFinite(CameraProjection projection) {
    if (projection case CameraProjectionOblique(:final heightOffset)
        when !heightOffset.isFinite) {
      logError(
        MapLogCategory.general,
        'MapOptions.cameraProjection: the heightOffset $heightOffset '
        "isn't finite, so the map keeps its projection",
      );
      return false;
    }
    return true;
  }

  @override
  void setRenderingPaused({required bool paused}) {
    _renderer?.paused = paused;
    // Camera animations advance only while the map renders. One that runs
    // now ends at its target, so its caller does not wait for the resume.
    final animation = _animation;
    final map = _map;
    if (!paused || animation == null || map == null) return;
    _animation = null;
    unawaited(map.updateCamera(mln.CameraUpdate(camera: animation.target)));
  }

  @override
  void didUpdateWidget(covariant MapLibreMap oldWidget) {
    final options = widget.options;
    if (oldWidget.options != options) unawaited(_applyOptions());
    if (oldWidget.options.style != options.style) {
      unawaited(_setStyle(options.style));
    } else if (oldWidget.options.globalState != options.globalState) {
      style?.applyGlobalState(options.globalState);
      _loadingStyle?.applyGlobalState(options.globalState);
    }
    super.didUpdateWidget(oldWidget);
  }

  /// Submits [camera] without waiting, so the map renders it next, in
  /// order with every later command.
  @override
  void applyCamera(CameraPosition camera) {
    final map = _map;
    if (map == null) return;
    _cancelAnimation();
    _endGestureMotion();
    _nextChangeReason = CameraChangeReason.programmatic;
    map.discarding.updateCamera(
      mln.CameraUpdate(camera: camera.toCameraUpdate().toMln()),
    );
  }

  @override
  void didUpdateCallbacks() {
    final eventMask = effectiveWidget.eventMask;
    final handle = _map;
    if (eventMask != _eventMask && handle != null) {
      _eventMask = eventMask;
      handle.discarding.setOptions(mln.MapOptions(eventMask: eventMask));
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    WidgetsBinding.instance.removeObserver(_memoryPressure);
    _disposed = true;
    _animation?.end(CameraAnimationResult.cancelled);
    _animation = null;
    // Pending annotation work must not reach the map once it is gone.
    detachAnnotations();
    _gestures.dispose();
    style?.dispose();
    _loadingStyle?.dispose();
    _shownView = null;
    _map = null;
    unawaited(_renderer?.dispose());
    super.dispose();
  }

  // Events

  void _onRuntimeEvent(mln.RuntimeEvent event) {
    if (_disposed) return;
    switch (event.type) {
      case mln.RuntimeEventType.mapCameraWillChange:
        if (_cameraMoving) {
          _addMoveParts(event);
          return;
        }
        _cameraMoving = true;
        _moveParts = mln.CameraChangePartFlag.none;
        _movements = const {};
        _addMoveParts(event);
        final reason =
            _nextChangeReason ??
            (_gestureActive
                ? CameraChangeReason.gesture
                : CameraChangeReason.map);
        _nextChangeReason = null;
        _moveReason = reason;
        effectiveWidget.onCameraMoveStart?.call(
          MapEventCameraMoveStart(reason: reason, movements: _movements),
        );
      case mln.RuntimeEventType.mapCameraIsChanging:
        _onCameraChanged();
      case mln.RuntimeEventType.mapCameraDidChange:
        _addMoveParts(event);
        _onCameraChanged();
        // A gesture publishes one change per pointer update and ends with
        // the gesture instead, and an animation changes the camera once per
        // transition until its last one ended. The recognizer's gesture
        // lasts through its glide and the snap to north after it.
        // A jump without transitions reports no motion change, so a change
        // without motion flags settles too.
        switch (event.payload) {
          case mln.RuntimeEventPayloadCameraChange(:final value):
            _onCameraMotion(
              gesture: value.gestureInProgress,
              transition: value.transitionInProgress,
            );
          default:
            _onCameraMotion(gesture: false, transition: false);
        }
      case mln.RuntimeEventType.mapCameraMotionChanged:
        // A gesture that ends without moving the camera, such as a release
        // too slow to glide, reports its end only here.
        if (event.payload case mln.RuntimeEventPayloadCameraMotion(
          :final value,
        )) {
          _onCameraMotion(
            gesture: value.gestureInProgress,
            transition: value.transitionInProgress,
          );
        }
      case mln.RuntimeEventType.mapStyleLoaded:
        unawaited(_onStyleLoaded());
      case mln.RuntimeEventType.mapIdle:
        effectiveWidget.onIdle?.call(const MapEventIdle());
      case mln.RuntimeEventType.mapSourceChanged:
        // A source learns its attribution once its tile set loads.
        unawaited(style?.refreshAttributions());
        final onSourceChanged = effectiveWidget.onSourceChanged;
        if (onSourceChanged == null) return;
        if (event.payload case mln.RuntimeEventPayloadSourceChanged(
          :final value,
        )) {
          onSourceChanged(MapEventSourceChanged(sourceId: value.sourceId));
        }
      case mln.RuntimeEventType.mapLoadingFailed:
        _onError(MapErrorKind.style, event.message);
      case mln.RuntimeEventType.mapRenderError:
        _onError(MapErrorKind.render, event.message);
      case mln.RuntimeEventType.mapGlyphsError:
        _onError(MapErrorKind.glyphs, event.message);
      case mln.RuntimeEventType.mapSpriteError:
        _onError(MapErrorKind.sprite, event.message);
      case mln.RuntimeEventType.mapLoadingStarted:
        effectiveWidget.onLoadingStarted?.call(const MapEventLoadingStarted());
      case mln.RuntimeEventType.mapLoadingFinished:
        effectiveWidget.onLoadingFinished?.call(
          const MapEventLoadingFinished(),
        );
      case mln.RuntimeEventType.mapStyleImageMissing:
        if (event.payload case mln.RuntimeEventPayloadStyleImage(
          :final value,
        )) {
          unawaited(_onStyleImageMissing(value.imageId));
        }
      case mln.RuntimeEventType.mapTileAction:
        final onTile = effectiveWidget.onTile;
        final action = switch (event.payload) {
          mln.RuntimeEventPayloadTileAction(:final value) => value,
          _ => null,
        };
        final operation = action?.operation.toMapTileOperation();
        if (onTile == null || action == null || operation == null) return;
        final tile = action.tileId;
        onTile(
          MapEventTile(
            operation: operation,
            sourceId: action.sourceId,
            z: tile.canonicalZ,
            x: tile.canonicalX,
            y: tile.canonicalY,
            overscaledZ: tile.overscaledZ,
          ),
        );
      case mln.RuntimeEventType.mapCameraNotch:
        final onCameraNotch = effectiveWidget.onCameraNotch;
        final notch = switch (event.payload) {
          mln.RuntimeEventPayloadCameraNotch(:final value) =>
            value.toMapEvent(),
          _ => null,
        };
        if (onCameraNotch == null || notch == null) return;
        onCameraNotch(notch);
      case mln.RuntimeEventType.mapRenderFrameFinished:
        final onRenderFrame = effectiveWidget.onRenderFrame;
        final frame = switch (event.payload) {
          mln.RuntimeEventPayloadRenderFrame(:final value) => value,
          _ => null,
        };
        if (onRenderFrame == null || frame == null) return;
        final stats = frame.stats;
        onRenderFrame(
          MapEventRenderFrame(
            fullyRendered: frame.mode == mln.RenderMode.full,
            stats: MapRenderingStats(
              encodingTime: _milliseconds(stats.encodingTimeMs),
              renderingTime: _milliseconds(stats.renderingTimeMs),
              drawCalls: stats.drawCallCount,
            ),
          ),
        );
      case mln.RuntimeEventType.mapRenderMapFinished:
        // The C API reports only fully rendered maps here.
        effectiveWidget.onRenderMap?.call(
          const MapEventRenderMap(fullyRendered: true),
        );
      case mln.RuntimeEventType.mapGlyphsRequested ||
          mln.RuntimeEventType.mapGlyphsLoaded:
        final onGlyphs = effectiveWidget.onGlyphs;
        final glyphs = switch (event.payload) {
          mln.RuntimeEventPayloadGlyphs(:final value) => value,
          _ => null,
        };
        if (onGlyphs == null || glyphs == null) return;
        onGlyphs(
          MapEventGlyphs(
            state: event.type == mln.RuntimeEventType.mapGlyphsLoaded
                ? MapResourceState.loaded
                : MapResourceState.requested,
            fontStack: glyphs.fontStack,
            first: glyphs.first,
            last: glyphs.last,
          ),
        );
      case mln.RuntimeEventType.mapSpriteRequested ||
          mln.RuntimeEventType.mapSpriteLoaded:
        final onSprite = effectiveWidget.onSprite;
        final sprite = switch (event.payload) {
          mln.RuntimeEventPayloadSprite(:final value) => value,
          _ => null,
        };
        if (onSprite == null || sprite == null) return;
        onSprite(
          MapEventSprite(
            state: event.type == mln.RuntimeEventType.mapSpriteLoaded
                ? MapResourceState.loaded
                : MapResourceState.requested,
            id: sprite.id,
            url: sprite.url,
          ),
        );
      default:
        break;
    }
  }

  /// Reports an error to [MapLibreMap.onError], or prints it while no
  /// callback is set, so it is never lost.
  void _onError(MapErrorKind kind, String message) {
    final onError = effectiveWidget.onError;
    if (onError == null) {
      debugPrint('maplibre_native: $message');
      return;
    }
    onError(MapEventError(kind: kind, message: message));
  }

  static Duration _milliseconds(double milliseconds) => Duration(
    microseconds: (milliseconds * Duration.microsecondsPerMillisecond).round(),
  );

  /// Reports the map's latest camera. [camera] instead follows the frame on
  /// screen, see [_onFrameShown].
  void _onCameraChanged() {
    final newCamera = _readCamera();
    if (newCamera == null || newCamera == _eventCamera) return;
    _eventCamera = newCamera;
    effectiveWidget.onCameraMove?.call(
      MapEventCameraMove(
        camera: newCamera,
        reason: _moveReason,
        movements: _movements,
      ),
    );
  }

  /// Moves [camera] and screen locations to the frame that Flutter shows
  /// next, so widgets over the map rebuild in the same frame as the map.
  void _onFrameShown(mln.RenderFrameResult frame) {
    if (_disposed) return;
    if (!_frameShown) {
      _frameShown = true;
      if (options.loadColor != null) setState(() {});
    }
    _shownView = frame.view;
    final shown = frame.view.camera.toCameraPosition();
    final terrain = style?.terrain;
    // Over terrain, every frame may draw heights that its tiles just loaded.
    final viewChanged =
        frame.generation != _shownExtentGeneration ||
        frame.view.projection != _shownViewProjection ||
        frame.view.viewport != _shownViewport ||
        terrain != null ||
        terrain != _shownTerrain;
    _shownExtentGeneration = frame.generation;
    _shownViewProjection = frame.view.projection;
    _shownViewport = frame.view.viewport;
    _shownTerrain = terrain;
    if (shown == camera && !viewChanged) return;
    setState(() {
      camera = shown;
      if (viewChanged) viewRevision++;
    });
  }

  /// Settles the camera once the map reports that neither a [gesture] (with
  /// its glide and snap) nor a [transition] runs.
  void _onCameraMotion({required bool gesture, required bool transition}) {
    if (gesture || transition) return;
    _endFling();
    _onCameraSettled();
  }

  /// Ends the move once neither a gesture, its glide, nor the gesture
  /// recognizer's eases move the camera.
  void _onCameraSettled() {
    if (_gestureActive || _gestures.moves) return;
    _onCameraIdle();
  }

  void _onCameraIdle() {
    if (!_cameraMoving) return;
    _cameraMoving = false;
    final onCameraMoveEnd = effectiveWidget.onCameraMoveEnd;
    final camera = _readCamera();
    if (onCameraMoveEnd == null || camera == null) return;
    onCameraMoveEnd(
      MapEventCameraMoveEnd(
        camera: camera,
        reason: _moveReason,
        movements: _movements,
      ),
    );
  }

  /// Submits [update] and waits until its transitions end: they complete,
  /// another change replaces or cancels them, or the map closes.
  Future<CameraAnimationResult> _submitCamera(
    mln.MapHandle map,
    mln.CameraUpdate update,
  ) async {
    _endGestureMotion();
    _nextChangeReason = CameraChangeReason.programmatic;
    final animates =
        update.mode != mln.CameraUpdateMode.jump && !isRenderingPaused;
    // A later camera write replaces the animation, whether or not it animates.
    final run = _CameraAnimationRun(update.camera);
    _animation = animates ? run : null;
    await map.updateCamera(
      update.copyWith(
        // A paused map does not advance animations, so it jumps.
        mode: isRenderingPaused ? mln.CameraUpdateMode.jump : null,
        animation: update.animation.copyWith(
          endHandler: mln.CameraTransitionHandler(
            callback: (end) {
              if (identical(_animation, run)) _animation = null;
              run.end(
                end.outcome == mln.CameraTransitionOutcome.completed
                    ? CameraAnimationResult.completed
                    : CameraAnimationResult.cancelled,
              );
            },
          ),
        ),
      ),
    );
    return run.result;
  }

  /// Cancels the running camera animation, for a gesture or [stopCamera].
  void _cancelAnimation() {
    final animation = _animation;
    if (animation == null) return;
    _animation = null;
    animation.cancelled = true;
    _map?.discarding.cancelCameraTransitions();
  }

  /// The style controller that [_onStyleLoaded] is filling, until it becomes
  /// [style].
  StyleControllerNative? _loadingStyle;

  Future<void> _onStyleLoaded() async {
    final map = _map;
    if (map == null) return;
    _styleLoading();
    if (_constraintsAfterStyle) {
      _constraintsAfterStyle = false;
      await _applyOptions();
      // dispose() released the styles; a new one would never be released.
      if (_disposed) return;
    }
    // The layers of MapLibreMap.layers go with the old style.
    detachAnnotations();
    // The style whose global state the map may still hold.
    final previous = _loadingStyle ?? style;
    style?.dispose();
    style = null;
    final styleController = StyleControllerNative(
      map,
      placementTransitions: _setPlacementTransitions,
    );
    _loadingStyle = styleController;
    // Before the style JSON is read, so that the first frames of the style
    // already show the values.
    styleController.applyGlobalState(options.globalState, previous: previous);
    // The style is only handed out once its layers and sources are known.
    await styleController.load();
    // dispose() releases only the newest loading style, and this method the
    // older ones.
    if (_disposed && _loadingStyle == styleController) return;
    // A style set while this one loaded leaves it empty and detached.
    if (_loadingStyle != styleController || styleController.replaced) {
      styleController.dispose();
      return;
    }
    _loadingStyle = null;
    style = styleController;
    if (!_styleReady.isCompleted) _styleReady.complete(styleController);
    effectiveWidget.onStyleLoaded?.call(styleController);
    attachAnnotations(styleController);
    // Refresh the widgets in MapLibreMap.children.
    setState(() {});
  }

  CameraPosition? _readCamera() {
    final map = _map;
    if (map == null || _disposed) return null;
    return map.getSnapshot().view.camera.toCameraPosition();
  }

  @override
  Future<List<SourceFeature>> querySourceFeatures(
    String sourceId, {
    String? sourceLayer,
    Expression<bool>? filter,
  }) async {
    final renderer = _renderer;
    if (renderer == null || _disposed) return const [];
    final features = await renderer.querySourceFeatures(
      sourceId,
      sourceLayerIds: sourceLayer == null ? null : [sourceLayer],
      filter: filter?.toJson(),
    );
    return [
      for (final queried in features)
        if (queried.feature case final Map<String, Object?> feature)
          SourceFeature(
            id: feature['id'],
            properties: _properties(feature),
            geometry: RenderedFeature.geometryFromJson(feature['geometry']),
            sourceLayer: _nonEmpty(queried.sourceLayerId),
          ),
    ];
  }

  @override
  Future<double> getClusterExpansionZoom(String sourceId, int clusterId) async {
    final zoom = await _queryFrame(
      (map) => map.getClusterExpansionZoom(sourceId, clusterId),
    );
    if (zoom == null) {
      throw StateError(
        'The map has no renderer to ask for the cluster $clusterId of '
        '"$sourceId": it was disposed, or its render target failed.',
      );
    }
    return zoom.toDouble();
  }

  @override
  Future<List<SourceFeature>> getClusterChildren(
    String sourceId,
    int clusterId,
  ) async => _clusterFeatures(
    await _queryFrame<Object?>(
      (map) => map.getClusterFeatures(
        sourceId,
        clusterId,
        const mln.ClusterFeatureSelection.children(),
      ),
    ),
  );

  @override
  Future<List<SourceFeature>> getClusterLeaves(
    String sourceId,
    int clusterId, {
    int limit = 10,
    int offset = 0,
  }) async => _clusterFeatures(
    await _queryFrame<Object?>(
      (map) => map.getClusterFeatures(
        sourceId,
        clusterId,
        mln.ClusterFeatureSelection.leaves(
          mln.ClusterLeafPage(limit: limit, offset: offset),
        ),
      ),
    ),
  );

  /// Asks [query] of the map's latest frame, which answers cluster queries,
  /// also while the map sleeps, or returns null once the map is disposed and
  /// while its render target is detached, see [MapRenderer.queryFrame].
  Future<T?> _queryFrame<T>(Future<T> Function(mln.MapHandle map) query) async {
    final renderer = _renderer;
    if (renderer == null || _disposed) return null;
    return renderer.queryFrame(query);
  }

  static List<SourceFeature> _clusterFeatures(Object? result) => [
    for (final feature in switch (result) {
      {'features': final List<Object?> features} => features,
      final List<Object?> features => features,
      _ => const <Object?>[],
    })
      if (feature case final Map<String, Object?> feature)
        SourceFeature(
          id: feature['id'],
          properties: _properties(feature),
          geometry: RenderedFeature.geometryFromJson(feature['geometry']),
        ),
  ];

  // MapController

  /// The map, for conversions in the view of [_shownView], so that screen
  /// locations match the map image.
  mln.MapHandle _viewMap() =>
      _map ?? (throw StateError('The map has not been created yet.'));

  // The map's latest camera, so it reflects a completed moveCamera. [camera]
  // instead follows the frame on screen, for widgets over the map.
  @override
  CameraPosition getCamera() =>
      _readCamera() ??
      camera ??
      (throw StateError('The map has not been created yet.'));

  @override
  Offset toScreenLocation(Geographic lngLat) =>
      toScreenLocations([lngLat]).single;

  @override
  Geographic toLngLat(Offset screenLocation) =>
      toLngLats([screenLocation]).single;

  @override
  List<Offset> toScreenLocations(List<Geographic> lngLats) => [
    for (final point in _viewMap().pixelsForLatLngs([
      for (final lngLat in lngLats) lngLat.toMln(),
    ], view: _shownView))
      point.toOffset(),
  ];

  @override
  List<Geographic> toLngLats(List<Offset> screenLocations) => [
    for (final lngLat in _viewMap().latLngsForPixels(
      [for (final screenLocation in screenLocations) screenLocation.toMln()],
      true,
      view: _shownView,
    ))
      lngLat.toGeographic(),
  ];

  @override
  double getMetersPerPixelAtLatitude(double latitude) {
    final map = _viewMap();
    final center = (_shownView ?? map.getSnapshot().view).camera.center;
    return map
            .getLocationInfo(
              mln.ViewLocationInfoField.metersPerPixel,
              view: _shownView,
              coordinate: mln.LatLng(
                latitude: latitude,
                longitude: center.longitude,
              ),
            )
            .metersPerPixel ??
        double.nan;
  }

  @override
  double? getTerrainElevation(Geographic lngLat) => _viewMap()
      .getLocationInfo(
        mln.ViewLocationInfoField.terrainElevation,
        view: _shownView,
        coordinate: lngLat.toMln(),
      )
      .elevationMeters;

  @override
  double? getNorthDirection([Geographic? lngLat]) => switch (_viewMap()
      .getLocationInfo(
        mln.ViewLocationInfoField.northDirection,
        view: _shownView,
        coordinate: lngLat?.toMln(),
      )
      .northDirection) {
    mln.NorthDirectionAngleDegrees(:final value) => value,
    _ => null,
  };

  @override
  GeoBox getVisibleBounds() {
    final area = _visibleArea(outline: true);
    final points = [...area.corners, ...area.outline];
    // Unwrapped, so that the points of a view across the antimeridian keep
    // their order; toGeoBox wraps them as visibleBoundsFor does.
    return mln.LatLngBounds(
      southwest: mln.LatLng(
        latitude: points.map((p) => p.latitude).reduce(min),
        longitude: points.map((p) => p.longitude).reduce(min),
      ),
      northeast: mln.LatLng(
        latitude: points.map((p) => p.latitude).reduce(max),
        longitude: points.map((p) => p.longitude).reduce(max),
      ),
    ).toGeoBox();
  }

  @override
  VisibleRegion getVisibleRegion() {
    final [farLeft, farRight, nearLeft, nearRight] = [
      for (final corner in _visibleArea(outline: false).corners)
        corner.toGeographic(),
    ];
    return VisibleRegion(
      farLeft: farLeft,
      farRight: farRight,
      nearLeft: nearLeft,
      nearRight: nearRight,
    );
  }

  /// The number of points on each side of the map widget, its corners
  /// included, that [_visibleArea] checks for an outline.
  static const _outlineSamples = 9;

  /// What the map widget shows of the map, as unwrapped coordinates.
  ///
  /// `corners` are the coordinates at the top-left, top-right, bottom-left
  /// and bottom-right corners. With [outline] set, `outline` holds the edge
  /// of the map along rays from the center of the widget to points around its
  /// border, which reaches the farthest part of a pitched globe that the
  /// corners miss.
  ///
  /// The map converts a pixel that shows no map, such as the sky above the
  /// horizon or the space around a globe, to a coordinate that it doesn't
  /// draw there, which shows as a pixel that doesn't round-trip. Such a
  /// corner moves along its side of the widget, else along the top or bottom
  /// edge, else towards the center, to the nearest pixel that shows the map.
  ({List<mln.LatLng> corners, List<mln.LatLng> outline}) _visibleArea({
    required bool outline,
  }) {
    final map = _viewMap();
    final view = _shownView;
    final size = context.size ?? Size.zero;
    final center = size.center(Offset.zero);

    // One conversion each way for every batch of pixels.
    (List<mln.LatLng>, List<bool>) check(List<Offset> pixels) {
      final lngLats = map.latLngsForPixels(
        [for (final pixel in pixels) pixel.toMln()],
        false,
        view: view,
      );
      final back = map.pixelsForLatLngs(lngLats, view: view);
      return (
        lngLats,
        [
          for (final (i, pixel) in pixels.indexed)
            (back[i].toOffset() - pixel).distance < 1,
        ],
      );
    }

    final cornerPixels = [
      Offset.zero,
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ];
    final (cornerLngLats, cornerOnMap) = check(cornerPixels);
    // A flat map, or a globe, that fills every corner fills the widget.
    if (cornerOnMap.every((on) => on)) {
      return (corners: cornerLngLats, outline: const []);
    }

    final centerOnMap = check([center]).$2.single;
    // The corner beside each corner along its side, then along the top or
    // bottom edge.
    const sides = [2, 3, 0, 1];
    const edges = [1, 0, 3, 2];
    // Each segment runs from a pixel without map to one with map, and is
    // bisected to the edge of the map.
    final segments = <(int, Offset, Offset)>[];
    final corners = [...cornerLngLats];
    for (final (i, pixel) in cornerPixels.indexed) {
      if (cornerOnMap[i]) continue;
      final target = cornerOnMap[sides[i]]
          ? cornerPixels[sides[i]]
          : cornerOnMap[edges[i]]
          ? cornerPixels[edges[i]]
          : centerOnMap
          ? center
          : null;
      if (target != null) segments.add((i, pixel, target));
    }
    final outlinePixels = !outline || !centerOnMap
        ? const <Offset>[]
        : [
            for (var i = 0; i < _outlineSamples - 1; i++) ...[
              Offset(size.width * i / (_outlineSamples - 1), 0),
              Offset(size.width, size.height * i / (_outlineSamples - 1)),
              Offset(size.width * (1 - i / (_outlineSamples - 1)), size.height),
              Offset(0, size.height * (1 - i / (_outlineSamples - 1))),
            ],
          ];
    final (outlineLngLats, outlineOnMap) = outlinePixels.isEmpty
        ? (const <mln.LatLng>[], const <bool>[])
        : check(outlinePixels);
    final outlineResult = [...outlineLngLats];
    for (final (i, pixel) in outlinePixels.indexed) {
      if (!outlineOnMap[i]) segments.add((corners.length + i, pixel, center));
    }

    final results = _bisectToMap(check, segments);
    for (final (index, lngLat) in results) {
      if (index < corners.length) {
        corners[index] = lngLat;
      } else {
        outlineResult[index - corners.length] = lngLat;
      }
    }
    return (corners: corners, outline: outlineResult);
  }

  /// Moves the start of each segment, which shows no map, towards its end,
  /// which does, until it is within half a pixel of the edge of the map.
  /// Every step checks all segments in one batch.
  static List<(int, mln.LatLng)> _bisectToMap(
    (List<mln.LatLng>, List<bool>) Function(List<Offset> pixels) check,
    List<(int, Offset, Offset)> segments,
  ) {
    if (segments.isEmpty) return const [];
    final off = [for (final (_, start, _) in segments) start];
    final on = [for (final (_, _, end) in segments) end];
    final lngLats = [...check(on).$1];
    bool unsettled() {
      for (var i = 0; i < segments.length; i++) {
        if ((on[i] - off[i]).distance > 0.5) return true;
      }
      return false;
    }

    while (unsettled()) {
      final middles = [
        for (var i = 0; i < segments.length; i++)
          Offset.lerp(off[i], on[i], 0.5)!,
      ];
      final (middleLngLats, middleOnMap) = check(middles);
      for (var i = 0; i < segments.length; i++) {
        if (middleOnMap[i]) {
          on[i] = middles[i];
          lngLats[i] = middleLngLats[i];
        } else {
          off[i] = middles[i];
        }
      }
    }
    return [
      for (final (i, (index, _, _)) in segments.indexed) (index, lngLats[i]),
    ];
  }

  @override
  bool isOccluded(Geographic lngLat) =>
      _viewMap()
          .getLocationInfo(
            mln.ViewLocationInfoField.occluded,
            view: _shownView,
            coordinate: lngLat.toMln(),
          )
          .occluded ??
      false;

  @override
  List<Offset> toWorldPoints(List<Geographic> lngLats) => [
    for (final point in _viewMap().worldPointsForLatLngs([
      for (final lngLat in lngLats) lngLat.toMln(),
    ], view: _shownView))
      Offset(point.x, point.y),
  ];

  @override
  List<Geographic> toLngLatsFromWorldPoints(List<Offset> worldPoints) => [
    for (final lngLat in _viewMap().latLngsForWorldPoints(
      [
        for (final point in worldPoints)
          mln.WorldPoint(x: point.dx, y: point.dy),
      ],
      true,
      view: _shownView,
    ))
      lngLat.toGeographic(),
  ];

  @override
  bool get isFullyLoaded => _map?.getSnapshot().fullyLoaded ?? false;

  @override
  Future<void> moveCamera(CameraUpdate update) async {
    final map = _map;
    if (map == null) return;
    final camera = await update.toMlnOn(map);
    if (_map != map) return;
    // A jump would replace a running animation, which then counts as
    // completed, so it is cancelled first.
    _cancelAnimation();
    await _submitCamera(map, mln.CameraUpdate(camera: camera));
  }

  @override
  Future<CameraAnimationResult> animateCamera(
    CameraUpdate update, {
    CameraAnimation animation = const CameraAnimation.ease(),
  }) async {
    final map = _map;
    if (map == null) return CameraAnimationResult.cancelled;
    final camera = await update.toMlnOn(map);
    if (_map != map) return CameraAnimationResult.cancelled;
    return _submitCamera(
      map,
      mln.CameraUpdate(
        mode: switch (animation) {
          CameraAnimationEase() => mln.CameraUpdateMode.ease,
          CameraAnimationFly() => mln.CameraUpdateMode.fly,
        },
        camera: camera,
        animation: animation.toMln(),
      ),
    );
  }

  @override
  Future<void> stopCamera() async => _cancelAnimation();

  @override
  Future<CameraPosition> cameraFor(CameraUpdate update) async {
    final map = _map;
    if (map == null) {
      throw StateError('The map has not been created yet.');
    }
    final current = getCamera();
    final camera = await update.toMlnOn(map);
    final center = camera.center;
    final focus = camera.focus;
    return CameraPosition(
      center: center?.toGeographic() ?? current.center,
      zoom: camera.zoom ?? current.zoom,
      bearing: camera.bearing ?? current.bearing,
      pitch: camera.pitch ?? current.pitch,
      roll: camera.roll ?? current.roll,
      focus: focus?.toAlignment() ?? current.focus,
      fieldOfView: camera.fieldOfView ?? current.fieldOfView,
      centerAltitude: camera.centerAltitude ?? current.centerAltitude,
    );
  }

  @override
  Future<GeoBox> visibleBoundsFor(CameraUpdate update) async {
    final map = _map;
    if (map == null) {
      throw StateError('The map has not been created yet.');
    }
    final camera = await update.toMlnOn(map);
    return (await map.latLngBoundsForCamera(camera)).toGeoBox();
  }

  @override
  bool get isCameraMoving => _cameraMoving;

  /// Switches the map's label placement transitions, see
  /// [StyleController.setPlacementTransitions].
  Future<void> _setPlacementTransitions({required bool enabled}) async {
    await _renderer?.setPlacementTransitions(enabled: enabled);
  }

  /// Counts [_setStyle] calls, so a style that loads after a newer one was
  /// set is dropped.
  var _styleRequest = 0;

  /// Starts to load [style], see [MapOptions.style]. Completes once the map
  /// has the style load, without waiting for the style document, as later
  /// commands run after it anyway.
  Future<void> _setStyle(MapStyle style) async {
    final map = _map;
    if (map == null) return;
    final request = ++_styleRequest;
    bool stale() => _map != map || request != _styleRequest;
    this.style?.markReplaced();
    _loadingStyle?.markReplaced();
    // Every newly loaded style starts with placement transitions on.
    unawaited(_setPlacementTransitions(enabled: true));
    _styleLoading();
    detachAnnotations();
    final Future<mln.CommandCompletion> load;
    switch (style) {
      case MapStyleJson(:final json):
        load = map.setStyle(mln.JsonDocument.text(jsonDecode(json)));
      case MapStyleUrl(:final url):
        load = map.setStyle(mln.JsonDocument.url(url));
      case MapStyleFile(:final path):
        load = map.setStyle(mln.JsonDocument.url(Uri.file(path).toString()));
      case MapStyleAsset(:final asset):
        final json = await DefaultAssetBundle.of(context).loadString(asset);
        if (stale()) return;
        load = map.setStyle(mln.JsonDocument.text(jsonDecode(json)));
    }
    // A style that fails to load is reported by the map's loading failed
    // event, and a newer style cancels this one.
    load.ignore();
  }

  @override
  Future<List<RenderedFeature>> queryRenderedFeatures(
    QueryGeometry geometry, {
    List<String>? layerIds,
    Expression<bool>? filter,
  }) async {
    final renderer = _renderer;
    // No layers to query matches nothing.
    if (renderer == null ||
        _disposed ||
        (layerIds != null && layerIds.isEmpty)) {
      return const [];
    }
    final features = await renderer.queryRenderedFeatures(
      switch (geometry) {
        QueryGeometryPoint(:final point) => mln.RenderedQueryGeometry.point(
          point.toMln(),
        ),
        QueryGeometryRect(:final rect) => mln.RenderedQueryGeometry.box(
          rect.toMln(),
        ),
        QueryGeometryLine(:final points) =>
          mln.RenderedQueryGeometry.lineString(
            mln.ScreenLineString(points: [for (final p in points) p.toMln()]),
          ),
        QueryGeometryViewport() => mln.RenderedQueryGeometry.box(
          (Offset.zero &
                  Size(
                    renderer.extent.width.toDouble(),
                    renderer.extent.height.toDouble(),
                  ))
              .toMln(),
        ),
      },
      layerIds: layerIds,
      filter: filter?.toJson(),
    );
    return [
      for (final queried in features)
        if (queried.feature case final Map<String, Object?> feature)
          RenderedFeature(
            id: feature['id'],
            properties: _properties(feature),
            geometry: RenderedFeature.geometryFromJson(feature['geometry']),
            sourceId: _nonEmpty(queried.sourceId),
            sourceLayer: _nonEmpty(queried.sourceLayerId),
            layerId: _nonEmpty(queried.layerId),
          ),
    ];
  }
}

/// The properties of a GeoJSON [feature], or none.
Map<String, Object?> _properties(Map<String, Object?> feature) =>
    switch (feature['properties']) {
      final Map<String, Object?> properties => properties,
      _ => const {},
    };

/// [value], or null for the empty string that the C API reports as absent.
String? _nonEmpty(String value) => value.isEmpty ? null : value;

/// The map's gesture recognizer, which [MapGestureDetector] hands the raw
/// pointers, wheel steps, trackpad pinches and keys. The recognizer moves
/// the camera itself, glides on after a release and eases discrete steps;
/// this ticks it when its results ask for it and tracks the camera moves of
/// its gestures, see `gestures.md`.
class _NativeGestures implements MapGestureTarget {
  _NativeGestures(this._state);

  final MapLibreMapStateNative _state;

  /// The clock of the recognizer's inputs and ticks.
  final _clock = Stopwatch()..start();

  mln.GestureRecognizerHandle? _recognizer;

  mln.GestureOptions? _options;

  @override
  ValueSetter<mln.GestureResult>? onResult;

  /// The next tick at a time the recognizer asked for, see [_schedule].
  Timer? _tickTimer;

  /// The frame callback of the next tick on a frame.
  int? _frameTick;

  /// Whether a pointer gesture drives the camera, and whether a trackpad's
  /// continuous deltas do.
  var _pointerGesture = false;
  var _deltaGesture = false;

  /// Whether a discrete delta or a tap zoom eases, until the recognizer asks
  /// for no more frames.
  var _easing = false;

  /// Whether a released gesture may still glide. The map applies gesture
  /// changes later than they're made, so camera changes from the gesture's
  /// last moves can arrive before its momentum starts. The move ends once
  /// the map reports its gesture over.
  var _flinging = false;

  /// Whether a released gesture's glide or the eases of discrete deltas may
  /// still move the camera.
  bool get moves => _flinging || _easing;

  @override
  bool get ready => _state._map != null && !_state._disposed;

  /// Stops tracking a running fling. Returns whether there was one.
  bool stopFling() {
    if (!_flinging) return false;
    _flinging = false;
    return true;
  }

  double get _now => _clock.elapsedMicroseconds / 1000;

  @override
  void setOptions(mln.GestureOptions options) {
    if (options == _options) return;
    _options = options;
    _recognizer?.setOptions(options);
  }

  @override
  void handle(mln.GestureInput input) {
    final map = _state._map;
    if (map == null || _state._disposed) return;
    final recognizer = _recognizer ??= map.gestureRecognizerCreate(
      options: _options,
    );
    switch (input) {
      case mln.GestureInputDelta(:final value) when value.discrete:
        _beginStep();
      case mln.GestureInputDelta() when !_deltaGesture:
        _deltaGesture = true;
        _syncGesture();
      default:
    }
    final result = recognizer.handle(input, _now);
    if (input is mln.GestureInputDeltaEnd && _deltaGesture) {
      _deltaGesture = false;
      _syncGesture();
    }
    _onResult(result);
  }

  void _onResult(mln.GestureResult result) {
    if (result.pointerGestureActive != _pointerGesture) {
      _pointerGesture = result.pointerGestureActive;
      _syncGesture();
    }
    // The recognizer zooms out on a two-finger tap itself; the detector
    // zooms on double taps with a discrete delta.
    final options = _options;
    if (options != null &&
        options.gestures.twoFingerTap.enabled != false &&
        options.axes.zoom != false &&
        result.events.any((event) => event is mln.GestureEventTwoFingerTap)) {
      _beginStep();
    }
    _schedule(result);
    onResult?.call(result);
  }

  /// Starts or ends the camera move of the gestures that drive the camera.
  void _syncGesture() {
    final active = _pointerGesture || _deltaGesture;
    if (active == _state._gestureActive) return;
    if (active) {
      // Ends a running camera animation or fling as its own move, so that
      // the gesture starts a move of its own with the reason gesture. The
      // runtime reports the end of the cancelled transition only later,
      // once the gesture is active, which would otherwise keep the old move
      // going.
      _state
        .._cancelAnimation()
        .._endFling()
        .._onCameraIdle()
        .._gestureActive = true
        .._nextChangeReason = CameraChangeReason.gesture;
      return;
    }
    // The glide, or the snap of the bearing to north, ends the move: the
    // map reports that its gesture is over.
    _state._gestureActive = false;
    _flinging = true;
  }

  /// A discrete step starts: the recognizer eases it, merged with the steps
  /// that follow quickly, as of a scroll wheel.
  void _beginStep() {
    // Ends a running camera animation as its own move, as [_syncGesture]
    // does, so that the step starts a move with the reason gesture. Steps
    // that follow each other stay one move.
    final animating = _state._animation != null;
    _state
      .._cancelAnimation()
      .._endFling();
    if (animating) _state._onCameraIdle();
    _state._nextChangeReason = CameraChangeReason.gesture;
    _easing = true;
  }

  /// Stops the eases of discrete deltas where they are, before a camera
  /// change that isn't part of them. Returns whether they ran.
  bool stopSteps() {
    if (!_easing) return false;
    _easing = false;
    _tickTimer?.cancel();
    _tickTimer = null;
    if (_frameTick case final id?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(id);
      _frameTick = null;
    }
    final recognizer = _recognizer;
    if (recognizer != null && !_state._disposed) {
      recognizer.handle(const mln.GestureInput.deltaCancel(), _now);
    }
    return true;
  }

  /// Ticks the recognizer when [result] asks for it: on the next frame
  /// while it eases or glides, or at a time for a long press or the end of
  /// idle deltas.
  void _schedule(mln.GestureResult result) {
    _tickTimer?.cancel();
    _tickTimer = null;
    final wasEasing = _easing;
    // Frames also come while a glide may reach a notch, which the glide's
    // own camera changes end.
    _easing = _easing && result.nextTick == mln.GestureNextTick.frame;
    if (result.nextTick == mln.GestureNextTick.frame) {
      if (_frameTick == null) {
        final scheduler = SchedulerBinding.instance;
        _frameTick = scheduler.scheduleFrameCallback((_) {
          _frameTick = null;
          _tick();
        });
        scheduler.scheduleFrame();
      }
    } else if (result.nextTick == mln.GestureNextTick.at) {
      final delay = max(0, result.nextTickMs - _now);
      _tickTimer = Timer(Duration(microseconds: (delay * 1000).round()), _tick);
    }
    if (wasEasing && !_easing) _state._onCameraSettled();
  }

  void _tick() {
    final recognizer = _recognizer;
    if (recognizer == null || _state._disposed) return;
    _onResult(recognizer.handle(const mln.GestureInput.tick(), _now));
  }

  /// Releases the recognizer with the map.
  void dispose() {
    _tickTimer?.cancel();
    if (_frameTick case final id?) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(id);
      _frameTick = null;
    }
    onResult = null;
    _recognizer?.dispose();
    _recognizer = null;
  }
}

/// A camera animation of [MapLibreMapStateNative.animateCamera].
class _CameraAnimationRun {
  _CameraAnimationRun(this.target);

  /// The camera that the animation ends at.
  final mln.CameraOptions target;

  /// Whether a gesture or [MapController.stopCamera] cancelled it, which the
  /// map may report as completed.
  bool cancelled = false;

  final _result = Completer<CameraAnimationResult>();

  Future<CameraAnimationResult> get result => _result.future;

  void end(CameraAnimationResult result) {
    if (_result.isCompleted) return;
    _result.complete(cancelled ? CameraAnimationResult.cancelled : result);
  }
}

/// Calls [onPressure] when the system reports low memory
/// ([WidgetsBindingObserver.didHaveMemoryPressure]), as Android and iOS do.
class _MemoryPressureObserver with WidgetsBindingObserver {
  _MemoryPressureObserver(this.onPressure);

  final void Function() onPressure;

  @override
  void didHaveMemoryPressure() => onPressure();
}
