import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart' show HardwareKeyboard;
import 'package:flutter/widgets.dart';
import 'package:maplibre_native/src/frame_pacer.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_native/src/network.dart';
import 'package:maplibre_native/src/registry.dart';
import 'package:maplibre_native/src/render_recovery.dart';
import 'package:maplibre_native/src/web/loader.dart';
import 'package:maplibre_native/src/web/mln/runtime.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLogCategory;
import 'package:web/web.dart' as web;

/// Loads the runtime of [loadNativeFfi] and creates a runtime that requests
/// its resources with the settings of `MapLibreNetwork`, knows the source
/// types of `MapLibreRegistry` and logs to `MapLibreLog`, for the map of a
/// [MapRenderer] and for the ones of `MapSnapshotter`, as `createRuntime` of
/// `database.dart` does on the other platforms.
Future<RuntimeHandle> createWebRuntime() async {
  await loadNativeFfi();
  listenToLog();
  // `mln` is this binding on web; the casts only satisfy the analyzer,
  // which resolves `mln` to the `dart:ffi` binding.
  final runtime = createRuntime(
    options: RuntimeOptions(registry: sharedRegistry() as RegistryHandle?),
  );
  try {
    await useNetworkSettings(runtime as mln.RuntimeHandle);
  } on Object {
    await runtime.release();
    rethrow;
  }
  return runtime;
}

/// Renders one MapLibre map into a canvas that an `HtmlElementView` shows.
///
/// The map renders on the runtime's core worker into the canvas, which the
/// browser composites with Flutter's own canvas. The renderer drives the map
/// as on the other platforms: it demands a frame, takes each rendered one,
/// and demands the next.
final class MapRenderer {
  MapRenderer._(
    this._runtime,
    this._map,
    this.viewType,
    this._canvas,
    this._extent,
  ) {
    web.window.addEventListener('contextmenu', _onContextMenu);
    _canvas
      ..addEventListener('webglcontextlost', _onContextLost)
      ..addEventListener('webglcontextrestored', _onContextRestored);
  }

  static var _nextViewId = 0;

  final RuntimeHandle _runtime;
  final web.HTMLCanvasElement _canvas;
  final MapHandle _map;

  /// The platform view type of the map's canvas, for an `HtmlElementView`.
  final String viewType;

  var _nextToken = 1;
  int? _pendingToken;
  var _disposed = false;
  LogicalExtent _extent;
  LogicalExtent? _pendingExtent;
  var _resizing = false;

  /// The map, for camera, style, and projection calls.
  MapHandle get map => _map;

  /// Whether the map renders into the canvas, so that queries of its latest
  /// frame find anything.
  bool get attached => !_disposed && !_detached;

  /// Whether a recovery detached the canvas, see [_recover].
  var _detached = false;

  /// Queries the features rendered at [geometry], in logical pixels.
  Future<List<RenderedFeature>> queryRenderedFeatures(
    RenderedQueryGeometry geometry, {
    List<String>? layerIds,
    Object? filter,
  }) => _map.queryRenderedFeatures(
    geometry,
    options: layerIds == null && filter == null
        ? null
        : RenderedFeatureQueryOptions(layerIds: layerIds, filter: filter),
  );

  /// Queries the features that the source [sourceId] loaded for rendering.
  Future<List<SourceFeature>> querySourceFeatures(
    String sourceId, {
    List<String>? sourceLayerIds,
    Object? filter,
  }) => _map.querySourceFeatures(
    sourceId,
    options: sourceLayerIds == null && filter == null
        ? null
        : SourceFeatureQueryOptions(
            sourceLayerIds: sourceLayerIds,
            filter: filter,
          ),
  );

  /// Asks [query] of the map's latest frame.
  Future<T?> queryFrame<T>(Future<T> Function(MapHandle map) query) async =>
      _disposed ? null : query(_map);

  /// Whether the renderer was disposed.
  bool get disposed => _disposed;

  /// The current logical extent of the map.
  LogicalExtent get extent => _pendingExtent ?? _extent;

  /// Receives every runtime event the map queues.
  void Function(RuntimeEvent event)? onEvent;

  /// Receives the render result of each frame once the canvas shows it.
  void Function(RenderFrameResult frame)? onFrameShown;

  /// Creates a renderer of [extent] whose map queues the events of
  /// [eventMask], and keeps tiles that leave the view in memory if
  /// [tileCache]. Terrain draws skirts between its tiles if [terrainSkirts],
  /// and the layers over it take at most [terrainDrapeMemoryLimit] bytes of
  /// GPU memory. [setUp] submits the map's first commands, such as its
  /// camera and style, before the map renders its first frame.
  static Future<MapRenderer> create({
    required LogicalExtent extent,
    required bool localIdeographs,
    String fallbackFontFaces = '',
    bool systemFonts = true,
    String textLanguage = '',
    bool tileCache = true,
    bool terrainSkirts = true,
    int? terrainDrapeMemoryLimit,
    RuntimeEventFlag? eventMask,
    Future<void> Function(MapHandle map)? setUp,
    void Function(RuntimeEvent event)? onEvent,
    void Function(RenderFrameResult frame)? onFrameShown,
  }) async {
    MapRenderer? renderer;
    final early = <RuntimeEvent>[];
    RuntimeHandle? runtime;
    MapHandle? map;
    final canvas = web.HTMLCanvasElement()
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.display = 'block'
      ..style.touchAction = 'none'
      // Flutter hit-tests every pointer and recognizes the gestures.
      ..style.pointerEvents = 'none';
    final viewType = 'maplibre-native-ffi-${_nextViewId++}';
    ui_web.platformViewRegistry.registerViewFactory(viewType, (_) => canvas);
    try {
      runtime = await createWebRuntime();
      await runtime.setEventHandler(
        handler: RuntimeEventHandler(
          callback: (events) => renderer?._started ?? false
              ? renderer!._onEvents(events)
              : early.addAll(events),
        ),
      );
      map = runtime.createMap(
        MapCreateOptions(
          initialExtent: extent,
          eventMask: eventMask,
          localIdeographsEnabled: localIdeographs,
          fallbackFontFaces: fallbackFontFaces,
          systemFontsEnabled: systemFonts,
          textLanguage: textLanguage,
          tileCacheEnabled: tileCache,
          terrainSkirtLength: terrainSkirts
              ? TerrainSkirtLength.auto
              : TerrainSkirtLength.none,
          terrainDrapeMemoryLimit: terrainDrapeMemoryLimit,
        ),
      );
      await Future.wait([map.ready, ?setUp?.call(map)]);
      await _attach(
        map,
        canvas,
        extent,
        Wake(callback: () => renderer?._drainFrames()),
      );
    } on Object {
      await map?.release();
      await runtime?.release();
      _loseContext(canvas);
      rethrow;
    }
    return renderer = MapRenderer._(runtime, map, viewType, canvas, extent)
      ..onEvent = onEvent
      ..onFrameShown = onFrameShown
      .._early = early
      ..demandFrame();
  }

  /// Attaches [map] to [canvas] at [extent]. An attach that fails leaves
  /// the map failed, so it detaches again.
  static Future<void> _attach(
    MapHandle map,
    web.HTMLCanvasElement canvas,
    LogicalExtent extent,
    Wake frameWake,
  ) async {
    final handle = webObjectOf(canvas);
    final Future<void> attached;
    try {
      attached = map.attachTarget(
        RenderTarget.webCanvas(
          WebCanvasTarget(
            logicalSize: LogicalSize(
              width: extent.width,
              height: extent.height,
            ),
            canvas: handle.pointer.address,
          ),
        ),
        RenderAttachOptions(
          driver: RenderDriverKind.coreWorker,
          frameWake: frameWake,
        ),
      );
    } finally {
      handle.close();
    }
    try {
      await attached;
    } on Object {
      try {
        await map.detachTarget();
      } on Object {
        // The canvas never attached.
      }
      rethrow;
    }
  }

  var _started = false;
  List<RuntimeEvent> _early = const [];

  /// Delivers the events that arrived before the renderer existed to
  /// [onEvent], and from then on every event as it arrives.
  void start() {
    if (_started) return;
    _started = true;
    final early = _early;
    _early = const [];
    _onEvents(early);
  }

  /// Resizes the map and its canvas. Resizes that arrive while one is in
  /// flight collapse into the latest.
  void resize(LogicalExtent extent) {
    if (extent == (_pendingExtent ?? _extent)) return;
    _pendingExtent = extent;
    if (_resizing) return;
    unawaited(_applyResizes());
  }

  Future<void> _applyResizes() async {
    _resizing = true;
    try {
      // A recovery attaches at the latest extent itself.
      while (_pendingExtent != null && !_disposed && !_detached) {
        final extent = _pendingExtent!;
        _pendingExtent = null;
        _extent = extent;
        await _map.resize(extent);
      }
    } on Object catch (error) {
      debugPrint('maplibre_native: resize failed: $error');
    } finally {
      _resizing = false;
    }
  }

  /// Whether the renderer stops demanding frames; the canvas keeps the last
  /// frame.
  bool get paused => _paused;
  var _paused = false;
  set paused(bool paused) {
    if (paused == _paused) return;
    _paused = paused;
    if (!paused) demandFrame();
  }

  /// The browser stops the page's animation frames while it is hidden, so
  /// the map needs no sleep of its own.
  void setAsleep({required bool asleep}) {}

  /// Whether the renderer settled asleep, which it never does on web.
  bool get asleep => false;

  /// Switches label placement transitions on or off, a setting of the map
  /// that styles leave as it is.
  Future<void> setPlacementTransitions({required bool enabled}) async {
    if (enabled == _placementTransitions) return;
    _placementTransitions = enabled;
    await _map.setOptions(MapOptions(enablePlacementTransitions: enabled));
  }

  /// Whether the app wants label placement transitions, as the map has them
  /// on by default.
  var _placementTransitions = true;

  /// Paces the frames to the browser's animation frames, which follow the
  /// display, as the web engine always reports a refresh rate of 60.
  late final _pacer = FramePacer(
    demandFrame,
    onDisplayFrame: (callback) =>
        web.window.requestAnimationFrame(((num _) => callback()).toJS),
  )..frameRate = null;

  /// The most frames per second that the map renders, such as a cap of the
  /// app, or null for one frame per display refresh, see [FramePacer].
  double? get frameRate => _pacer.frameRate;
  set frameRate(double? rate) => _pacer.frameRate = rate;

  /// Arms a demand that renders the map's next update, and waits for one
  /// when there is none yet, at most [frameRate] times per second.
  void demandFrame() {
    if (_disposed ||
        _detached ||
        _paused ||
        _pendingToken != null ||
        !_pacer.ready()) {
      return;
    }
    final token = _nextToken++;
    _pendingToken = token;
    try {
      _map.demandFrame(
        FrameDemand(flags: FrameDemandFlag.waitForUpdate, token: token),
      );
      _pacer.sent();
    } on MaplibreException catch (error) {
      _pendingToken = null;
      _recover('a frame demand failed: $error');
    }
  }

  void _drainFrames() {
    if (_disposed) return;
    RenderFrameResult? result;
    for (final candidate in _map.drainFrameResults()) {
      if (candidate.token == _pendingToken) result = candidate;
    }
    if (result == null) return;
    _pendingToken = null;
    if (result.disposition == RenderResult.rendered) {
      _pacer.rendered();
      _recovery.succeeded();
      _completeCaptures();
      _showFrame(result);
      demandFrame();
    } else if (result.disposition == RenderResult.targetNotReady) {
      Timer(const Duration(milliseconds: 16), demandFrame);
    } else if (result.disposition == RenderResult.failed) {
      _recover(_map.getRenderFailure());
    } else {
      demandFrame();
    }
  }

  /// Whether a recovery from a render failure is queued, see [_recover].
  var _recovering = false;

  /// Whether the canvas lost its WebGL context and has yet to get it back.
  var _contextLost = false;

  final _recovery = RenderRecovery();

  /// Detaches the failed canvas and attaches it again after the map
  /// reported a render failure. Failures in a row wait longer, see
  /// [RenderRecovery], and a canvas that lost its WebGL context waits until
  /// the browser restores it. The failure goes to `MapLibreLog`.
  void _recover(String failure) {
    if (_recovering || _disposed) return;
    final delay = _recovery.failed();
    if (delay == null) {
      logError(
        MapLogCategory.setup,
        'rendering keeps failing, giving up: $failure',
      );
      return;
    }
    _recovering = true;
    logError(
      MapLogCategory.setup,
      'rendering failed, attaching the canvas again: $failure',
    );
    if (!_contextLost) Timer(delay, () => unawaited(_reattach()));
  }

  Future<void> _reattach() async {
    if (_disposed) return;
    try {
      if (!_detached) {
        _detached = true;
        _pendingToken = null;
        await _map.detachTarget();
      }
      if (_disposed) return;
      final extent = this.extent;
      await _attach(_map, _canvas, extent, Wake(callback: _drainFrames));
      _detached = false;
      if (_extent != extent) {
        _extent = extent;
        await _map.resize(extent);
      }
    } on Object catch (error) {
      logError(MapLogCategory.setup, 'attaching the canvas failed: $error');
      _recovering = false;
      _recover('the canvas did not attach');
      return;
    }
    _recovering = false;
    // A resize that came during the attach.
    if (_pendingExtent != null && !_resizing) unawaited(_applyResizes());
    demandFrame();
  }

  /// Keeps the browser from dropping the canvas's WebGL context for good,
  /// so that it fires `webglcontextrestored`.
  late final JSFunction _onContextLost = ((web.Event event) {
    event.preventDefault();
    _contextLost = true;
  }).toJS;

  late final JSFunction _onContextRestored = ((web.Event event) {
    _contextLost = false;
    if (_recovering && !_disposed) unawaited(_reattach());
  }).toJS;

  void _showFrame(RenderFrameResult frame) {
    final onFrameShown = this.onFrameShown;
    if (_disposed || onFrameShown == null) return;
    onFrameShown(frame);
  }

  void _onEvents(List<RuntimeEvent> events) {
    if (_disposed) return;
    final onEvent = this.onEvent;
    if (onEvent == null) return;
    events.forEach(onEvent);
  }

  /// The canvas never changes, so the view never has to be rebuilt for it.
  void Function()? onTextureChanged;

  /// The widget that shows the map's canvas.
  ///
  /// Flutter hit-tests every pointer and recognizes the gestures; an opaque
  /// platform view would win every pointer the arena sweeps.
  ///
  /// A right click on the map rotates it instead of opening the browser's
  /// context menu. So does a Ctrl click, which opens the menu only on macOS:
  /// elsewhere no `contextmenu` event would clear the flag.
  Widget buildView() => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) => _blocksContextMenu =
        event.kind == PointerDeviceKind.mouse &&
        (event.buttons & kSecondaryMouseButton != 0 ||
            defaultTargetPlatform == TargetPlatform.macOS &&
                HardwareKeyboard.instance.isControlPressed),
    child: HtmlElementView(
      viewType: viewType,
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
    ),
  );

  /// Whether the next `contextmenu` event of the page comes from a pointer
  /// that went down on this map. Flutter receives the pointer before the
  /// browser fires the event, which follows the press or the release.
  var _blocksContextMenu = false;

  late final JSFunction _onContextMenu = ((web.Event event) {
    if (!_blocksContextMenu) return;
    _blocksContextMenu = false;
    event.preventDefault();
  }).toJS;

  /// The captures that wait for the next frame.
  final _captures = <Completer<web.HTMLCanvasElement?>>[];

  /// Copies the frame that the canvas just received for the waiting
  /// captures. The canvas keeps no drawing buffer, so its frame can only be
  /// read until the browser shows it, in the task that drew it.
  void _completeCaptures() {
    if (_captures.isEmpty) return;
    final copy = web.HTMLCanvasElement()
      ..width = _canvas.width
      ..height = _canvas.height;
    (copy.getContext('2d')! as web.CanvasRenderingContext2D).drawImage(
      _canvas,
      0,
      0,
    );
    for (final capture in _captures) {
      capture.complete(copy);
    }
    _captures.clear();
  }

  /// The next frame of the map, as a PNG of [pixelRatio] image pixels per
  /// logical pixel, or null if the map is disposed before it renders one.
  Future<Uint8List?> takeSnapshot(double pixelRatio) async {
    if (_disposed) return null;
    final capture = Completer<web.HTMLCanvasElement?>();
    _captures.add(capture);
    if (_pendingToken == null) {
      // Paused, or between frames: a frame of its own.
      final token = _nextToken++;
      _pendingToken = token;
      _map.demandFrame(FrameDemand(flags: FrameDemandFlag.force, token: token));
    } else {
      // The pending demand waits for an update, which a repaint is.
      unawaited(_map.requestRepaint());
    }
    final frame = await capture.future;
    if (frame == null) return null;
    final width = (_extent.width * pixelRatio).ceil();
    final height = (_extent.height * pixelRatio).ceil();
    var canvas = frame;
    if (frame.width != width || frame.height != height) {
      canvas = web.HTMLCanvasElement()
        ..width = width
        ..height = height;
      (canvas.getContext('2d')! as web.CanvasRenderingContext2D)
        ..imageSmoothingQuality = 'high'
        ..drawImage(frame, 0, 0, width, height);
    }
    final blob = Completer<web.Blob?>();
    void onBlob(web.Blob? data) => blob.complete(data);
    canvas.toBlob(onBlob.toJS, 'image/png');
    final png = await blob.future;
    if (png == null) return null;
    final buffer = await png.arrayBuffer().toDart;
    return buffer.toDart.asUint8List();
  }

  /// Detaches the canvas and releases the map and runtime.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _pacer.dispose();
    for (final capture in _captures) {
      capture.complete(null);
    }
    _captures.clear();
    web.window.removeEventListener('contextmenu', _onContextMenu);
    _canvas
      ..removeEventListener('webglcontextlost', _onContextLost)
      ..removeEventListener('webglcontextrestored', _onContextRestored);
    await _map.release();
    await _runtime.release();
    _loseContext(_canvas);
  }

  /// Releases the WebGL context of [canvas] now. Browsers allow a few live
  /// WebGL contexts per page, and would keep it until the canvas is
  /// collected.
  static void _loseContext(web.HTMLCanvasElement canvas) {
    final gl = canvas.getContext('webgl2') ?? canvas.getContext('webgl');
    // WebGL 1 and 2 contexts share `getExtension`.
    final extension = (gl as web.WebGL2RenderingContext?)?.getExtension(
      'WEBGL_lose_context',
    ) as web.WEBGL_lose_context?;
    extension?.loseContext();
  }
}
