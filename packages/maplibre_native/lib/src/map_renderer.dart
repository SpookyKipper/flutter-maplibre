import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/widgets.dart';
import 'package:maplibre_native/src/android/android_target.dart';
import 'package:maplibre_native/src/darwin/darwin_target.dart';
import 'package:maplibre_native/src/database.dart';
import 'package:maplibre_native/src/desktop/desktop_target.dart';
import 'package:maplibre_native/src/frame_pacer.dart';
import 'package:maplibre_native/src/frame_target.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/render_recovery.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLibreLog, MapLogCategory;

/// Creates the frame target of the current platform.
FrameTarget _createTarget(LogicalExtent extent) {
  if (Platform.isAndroid) return createAndroidTarget(extent);
  if (Platform.isIOS || Platform.isMacOS) return createDarwinTarget();
  return createDesktopTarget();
}

/// The device that the maps of the current platform render with, which the
/// targets of [_createTarget] use too, for maps without a Flutter texture
/// such as the ones of `MapSnapshotter`. Null where the C library picks it.
GpuDeviceHandle? mapGpuDevice() {
  if (Platform.isAndroid) return androidGpuDevice();
  if (Platform.isIOS || Platform.isMacOS) return darwinGpuDevice;
  return desktopGpuDevice;
}

/// Renders one MapLibre map into a Flutter texture.
///
/// The [FrameTarget] of each platform decides how frames reach Flutter: see
/// `createDesktopTarget` (Windows and Linux), `createAndroidTarget`, and
/// `createDarwinTarget` (iOS and macOS). The renderer drives the map the same
/// way on every platform: it demands a frame, hands each rendered one to its
/// target, and demands the next.
final class MapRenderer implements FrameTargetHost {
  MapRenderer._(this._runtime, this._map, this._target, this._extent)
    : _mapExtent = _extent {
    _target.host = this;
  }

  final RuntimeHandle _runtime;
  final MapHandle _map;
  final FrameTarget _target;

  /// The Flutter texture id to show in a `Texture` widget. It can change
  /// over the renderer's life: on iOS and macOS, a map that wakes shows a new
  /// texture, and [onTextureChanged] runs then; see [setAsleep].
  int get textureId => _target.textureId;

  /// Whether frames reach Flutter without a CPU copy.
  bool get isZeroCopy => _target.isZeroCopy;

  var _nextToken = 1;
  int? _pendingToken;
  var _disposed = false;
  LogicalExtent _extent;

  /// The extent that the map was last sized to, which stays while the
  /// renderer sleeps through a resize.
  LogicalExtent _mapExtent;
  LogicalExtent? _pendingExtent;
  var _resizing = false;

  /// Serializes frame presentation and target changes, because a frame must
  /// not be acquired while the map replaces its target.
  Future<void> _gpuQueue = Future.value();

  /// The map, for camera, style, and projection calls.
  MapHandle get map => _map;

  /// Queries the features rendered at [geometry], in logical pixels. The
  /// C API answers asynchronously from the map's latest frame, also while
  /// the renderer sleeps. Finds none while the target is detached, see
  /// [queryFrame].
  Future<List<RenderedFeature>> queryRenderedFeatures(
    RenderedQueryGeometry geometry, {
    List<String>? layerIds,
    Object? filter,
  }) async =>
      await queryFrame(
        (map) => map.queryRenderedFeatures(
          geometry,
          options: layerIds == null && filter == null
              ? null
              : RenderedFeatureQueryOptions(layerIds: layerIds, filter: filter),
        ),
      ) ??
      const [];

  /// Queries the features that the source [sourceId] loaded for rendering.
  /// Finds none while the target is detached, see [queryFrame].
  Future<List<SourceFeature>> querySourceFeatures(
    String sourceId, {
    List<String>? sourceLayerIds,
    Object? filter,
  }) async =>
      await queryFrame(
        (map) => map.querySourceFeatures(
          sourceId,
          options: sourceLayerIds == null && filter == null
              ? null
              : SourceFeatureQueryOptions(
                  sourceLayerIds: sourceLayerIds,
                  filter: filter,
                ),
        ),
      ) ??
      const [];

  /// Whether the map has a target, so that queries of its latest frame,
  /// such as clusters of a GeoJSON source, find anything. A sleeping map
  /// keeps its target, see [setAsleep]. False after a wake or a recovery
  /// failed, until the target attaches again.
  bool get attached => !_detached;

  /// Asks [query] of the map's latest frame, or returns null while the
  /// target is detached, also when a recovery or a failed wake detaches it
  /// before the map answers. Other errors reach the caller, also while the
  /// map sleeps.
  Future<T?> queryFrame<T>(Future<T> Function(MapHandle map) query) async {
    if (_detached) return null;
    final attachment = _attachment;
    try {
      return await query(_map);
    } on Object {
      if (_detached || attachment != _attachment) return null;
      rethrow;
    }
  }

  /// Counts the detaches, so that a query or a presentation knows whether
  /// the target it asked was detached meanwhile.
  var _attachment = 0;

  /// Whether the renderer settled asleep, see [setAsleep].
  bool get asleep => _asleep;

  @override
  bool get disposed => _disposed;

  /// The current logical extent of the map.
  @override
  LogicalExtent get extent => _pendingExtent ?? _extent;

  /// Receives every runtime event the map queues.
  void Function(RuntimeEvent event)? onEvent;

  /// Receives the render result of each frame once Flutter can show it, so
  /// overlays can follow what is on screen rather than the latest camera,
  /// which the map image reaches a frame or two later. Conversions for the
  /// result's view match the frame.
  ///
  /// On Windows, Linux, iOS, and macOS Flutter shows the frame in its next
  /// frame. On Android the frame went to the Surface, and Flutter takes the
  /// newest image there, which is nearly always the same one.
  void Function(RenderFrameResult frame)? onFrameShown;

  /// Creates a renderer of [extent] whose map queues the events of
  /// [eventMask] and draws CJK ideographs, kana and Hangul with local fonts
  /// if [localIdeographs], or the style's glyphs otherwise. What the style's
  /// glyphs can't draw comes from the font files of [fallbackFontFaces] (the
  /// JSON of `MapCreateOptions.fallbackFontFaces`), then from the system's
  /// fonts if [systemFonts], in the forms of the BCP 47 [textLanguage] where
  /// fonts have them. The map keeps tiles that leave the view in memory if
  /// [tileCache]. Terrain draws skirts between its tiles if [terrainSkirts],
  /// and the layers over it take at most [terrainDrapeMemoryLimit] bytes of
  /// GPU memory.
  ///
  /// [setUp] submits the map's first commands, such as its camera and style,
  /// which the map runs once it is created and before it renders its first
  /// frame. Tests can render into the target that [createTarget] creates
  /// instead of the platform's.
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
    @visibleForTesting FrameTarget Function(LogicalExtent extent)? createTarget,
  }) async {
    // Also initializes the platform's graphics context, which Android needs
    // before the C library's first use.
    final target = createTarget?.call(extent) ?? _createTarget(extent);

    // Wakes can arrive before the renderer exists; their work waits for the
    // next wake then. Events are delivered once, so the ones that arrive
    // before the renderer starts are kept until then.
    MapRenderer? renderer;
    final early = <RuntimeEvent>[];
    RuntimeHandle? runtime;
    MapHandle? map;
    try {
      runtime = await createRuntime();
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
      // Commands run once the map is created, so they need not wait for it.
      await Future.wait([map.ready, ?setUp?.call(map)]);
      try {
        await target.attach(
          map,
          extent,
          Wake(callback: () => renderer?._drainFrames()),
        );
      } on Object {
        await _detachQuietly(target, map);
        rethrow;
      }
    } on Object {
      await map?.release();
      await runtime?.release();
      target.dispose();
      rethrow;
    }

    return renderer = MapRenderer._(runtime, map, target, extent)
      ..onEvent = onEvent
      ..onFrameShown = onFrameShown
      .._early = early
      ..demandFrame();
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

  /// Runs [action] after every earlier queued GPU action.
  @override
  Future<T> onGpuQueue<T>(Future<T> Function() action) {
    final result = _gpuQueue.then((_) => action());
    _gpuQueue = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }

  /// Resizes the map and its texture. Resizes that arrive while one is in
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
      while (_pendingExtent != null && !_disposed) {
        final extent = _pendingExtent!;
        _pendingExtent = null;
        _extent = extent;
        await onGpuQueue(() async {
          // A sleeping renderer takes the extent when it wakes.
          if (_disposed || _asleep) return;
          await _target.resize(_map, extent);
          _mapExtent = extent;
        });
      }
    } on Object catch (error) {
      debugPrint('maplibre_native: resize failed: $error');
    } finally {
      _resizing = false;
    }
  }

  /// Whether the renderer stops demanding frames. The map, its target and
  /// the texture stay, and the texture keeps the last frame. A demand that is
  /// already armed still renders one more frame. On resume, the next frame
  /// shows the map's latest update. A woken renderer renders until its first
  /// complete frame even while paused, see [setAsleep].
  bool get paused => _paused;
  var _paused = false;
  set paused(bool paused) {
    if (paused == _paused) return;
    _paused = paused;
    if (!paused) demandFrame();
  }

  /// Whether the map stopped rendering and the texture is given up, see
  /// [setAsleep].
  var _asleep = false;

  /// Whether the target is detached from the map, after a sleep or a wake
  /// that failed or during a recovery from a render failure, so the next
  /// wake attaches it anew instead of giving it back.
  var _detached = false;

  /// Whether rendering failed while the map slept, so the next wake attaches
  /// the target anew, as a recovery does.
  var _failedAsleep = false;

  /// What the last [setAsleep] asked for, which [_settle] brings the renderer
  /// to on the GPU queue.
  var _wantAsleep = false;

  /// Whether the woken renderer renders even while [paused], as its texture
  /// does not show the whole map yet: until its first complete frame.
  var _owesCompleteFrame = false;

  /// Called after a wake replaced the texture, so the [textureId] shown has to
  /// change with it.
  void Function()? onTextureChanged;

  final GlobalKey _snapshotBoundary = GlobalKey();

  /// The widget that shows the map's frames.
  ///
  /// A repaint boundary around the texture gives [takeSnapshot] a layer it
  /// can draw, holding the map alone and none of the widgets over it.
  Widget buildView() => _SnapshotBoundary(
    key: _snapshotBoundary,
    child: Texture(textureId: textureId),
  );

  /// The frame on screen as a PNG of [pixelRatio] image pixels per logical
  /// pixel, or null while the view has yet to paint.
  Future<Uint8List?> takeSnapshot(double pixelRatio) async {
    final boundary = _snapshotBoundary.currentContext?.findRenderObject();
    // Waiting for the map to paint would deadlock a caller that drives the
    // frames itself, such as a widget test, so a map that has yet to paint
    // gives null instead.
    if (boundary is! _RenderSnapshotBoundary ||
        !boundary.hasPainted ||
        // A boundary that was dirtied since it painted still holds the
        // layer of the frame before, which toImage asserts against.
        boundary.debugNeedsPaint ||
        boundary.size.isEmpty) {
      return null;
    }
    final image = await boundary.toImage(pixelRatio: pixelRatio);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data == null ? null : Uint8List.sublistView(data);
    } finally {
      image.dispose();
    }
  }

  /// Puts the map to sleep while the app is hidden, or wakes it; the last
  /// call wins however the transitions queued before it interleave.
  ///
  /// Asleep, the map renders nothing and the target releases its textures
  /// ([FrameTarget.release]), and gives up its Flutter texture where the
  /// platform keeps memory for it; the map keeps its render session, with
  /// its style, sources, camera, loaded tiles and label placement, and
  /// queries still answer. Awake again, the target gets new textures and
  /// renders the map, under a new [textureId] on iOS and macOS, and renders
  /// even while [paused] until its first complete frame. A wake that fails
  /// is logged to [MapLibreLog], detaches the target and leaves the renderer
  /// asleep, and the next wake attaches it anew. See "A map sleeps while the
  /// app is hidden" in `.agents/decisions/architecture.md`.
  void setAsleep({required bool asleep}) {
    if (asleep == _wantAsleep) return;
    _wantAsleep = asleep;
    unawaited(onGpuQueue(_settle));
  }

  Future<void> _settle() async {
    if (_disposed || _wantAsleep == _asleep) return;
    if (_wantAsleep) return _sleep();
    // Asleep is where a failed wake leaves the renderer, so the next wake
    // tries again.
    if (!await _wake()) _wantAsleep = true;
  }

  /// Stops rendering, has the target release its textures and gives up the
  /// Flutter texture.
  Future<void> _sleep() async {
    _asleep = true;
    _pendingToken = null;
    try {
      await _target.release(_map);
    } on Object catch (error) {
      // A target that failed, for example just before the app hid, can't be
      // released; the next wake attaches it anew.
      _logError('releasing the render target failed, detaching it: $error');
      await _detachQuietly(_target, _map);
      _markDetached();
    }
    _target.releaseTexture();
  }

  /// Stops rendering, detaches the target and gives up the Flutter texture,
  /// so the next [_wake] attaches the target anew.
  Future<void> _detach() async {
    _asleep = true;
    _markDetached();
    _pendingToken = null;
    try {
      await _target.detach(_map);
    } on Object catch (error) {
      _logError('detaching the render target failed: $error');
    }
    _target.releaseTexture();
  }

  /// Records that the target left the map, so frames and queries of the
  /// target before are dropped, and the next wake attaches anew.
  void _markDetached() {
    _detached = true;
    _attachment++;
  }

  /// Gives the target back to the map, or attaches it anew after a detach
  /// or a failure, and tells whether it did; a failure is logged, detaches
  /// the target and leaves the renderer asleep.
  Future<bool> _wake() async {
    final extent = this.extent;
    try {
      _target.restoreTexture();
      if (_failedAsleep && !_detached) {
        await _detachQuietly(_target, _map);
        _markDetached();
      }
      _failedAsleep = false;
      if (!_detached) {
        try {
          await _target.restore(_map, extent);
        } on Object catch (error) {
          _logError('giving the target back failed, attaching it: $error');
          await _detachQuietly(_target, _map);
          _markDetached();
        }
      }
      if (_detached) {
        await _target.attach(_map, extent, Wake(callback: _drainFrames));
      }
      // A target that stayed attached keeps the size it slept at, and a new
      // one takes only the logical size, as the map keeps its scale factor,
      // so a size that changed during the sleep needs a resize. The map's own
      // view can't tell: a window target derives its scale factor from the
      // window's pixels, which are rounded.
      if (extent != _mapExtent) {
        await _target.resize(_map, extent);
      }
    } on Object catch (error) {
      _logError('waking the map failed: $error');
      await _detachQuietly(_target, _map);
      _markDetached();
      _target.releaseTexture();
      return false;
    }
    _detached = false;
    _extent = extent;
    _mapExtent = extent;
    _pendingExtent = null;
    _asleep = false;
    _owesCompleteFrame = true;
    onTextureChanged?.call();
    demandFrame();
    return true;
  }

  /// Detaches [target] from [map] after an attach that failed, which leaves
  /// the map failed until it detaches.
  static Future<void> _detachQuietly(FrameTarget target, MapHandle map) async {
    try {
      await target.detach(map);
    } on Object {
      // The target never attached.
    }
  }

  static void _logError(String message) =>
      logError(MapLogCategory.setup, message);

  /// Switches label placement transitions on or off, a setting of the map
  /// that styles leave as it is.
  Future<void> setPlacementTransitions({required bool enabled}) =>
      _map.setOptions(MapOptions(enablePlacementTransitions: enabled));

  late final _pacer = FramePacer(demandFrame);

  /// The most frames per second that the map renders, such as the refresh
  /// rate of the display, see [FramePacer].
  double? get frameRate => _pacer.frameRate;
  set frameRate(double? rate) => _pacer.frameRate = rate;

  /// Arms a demand that renders the map's next update, and waits for one
  /// when there is none yet, at most [frameRate] times per second.
  @override
  void demandFrame() {
    if (_disposed ||
        _asleep ||
        (_paused && !_owesCompleteFrame) ||
        _pendingToken != null ||
        !_target.acceptsFrames ||
        !_pacer.ready()) {
      return;
    }
    final token = _nextToken++;
    _pendingToken = token;
    try {
      // A woken map that still shows its last frame has nothing new to draw,
      // so it draws one anyway until the complete frame it owes.
      final flags = _owesCompleteFrame
          ? FrameDemandFlag.force
          : _target.demandFlags;
      _map.demandFrame(FrameDemand(flags: flags, token: token));
      _pacer.sent();
    } on MaplibreException catch (error) {
      // Rendering failed before the demand, which the next drain reports.
      _pendingToken = null;
      _recover('a frame demand failed: $error');
    }
  }

  void _drainFrames() {
    if (_disposed) return;
    if (_asleep) {
      // A result left in the queue would keep the map from waking the
      // renderer for the next one, so the results of a sleep go unseen,
      // except a failure, after which the next wake attaches anew.
      for (final result in _map.drainFrameResults()) {
        if (result.disposition == RenderResult.failed && !_failedAsleep) {
          _failedAsleep = true;
          _logError(
            'rendering failed while asleep: ${_map.getRenderFailure()}',
          );
        }
      }
      return;
    }
    final attachment = _attachment;
    RenderFrameResult? result;
    for (final candidate in _map.drainFrameResults()) {
      if (candidate.token == _pendingToken) result = candidate;
    }
    if (result == null) return;
    _pendingToken = null;
    if (result.disposition == RenderResult.rendered) {
      _pacer.rendered();
      final frame = result;
      unawaited(onGpuQueue(() => _present(attachment, frame)));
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

  final _recovery = RenderRecovery();

  /// Detaches the failed target and attaches it again after the map
  /// reported a render failure such as a lost GPU device.
  /// Failures in a row wait longer, see [RenderRecovery]. The failure goes
  /// to [MapLibreLog].
  void _recover(String failure) {
    if (_recovering || _disposed || _asleep) return;
    _scheduleReattach(failure);
  }

  void _scheduleReattach(String failure) {
    final delay = _recovery.failed();
    if (delay == null) {
      _logError('rendering keeps failing, giving up: $failure');
      // A wake of the app tries again, as after a failed wake.
      if (_asleep) _wantAsleep = true;
      return;
    }
    _recovering = true;
    _logError('rendering failed, attaching the target again: $failure');
    final attachment = _attachment;
    Timer(delay, () => unawaited(onGpuQueue(() => _reattach(attachment))));
  }

  /// Attaches the target of [attachment] again, unless a wake attached a
  /// new one meanwhile.
  Future<void> _reattach(int attachment) async {
    _recovering = false;
    // A sleep that the app asked for wins: its release of the failed target
    // fails and detaches it, or the wake after it attaches anew.
    if (_disposed || _wantAsleep || attachment != _attachment) return;
    if (!_detached) await _detach();
    // The app may have asked for a sleep while the target detached; its
    // settle, queued after this, finds the renderer asleep already.
    if (_disposed || _wantAsleep) return;
    if (!await _wake()) _scheduleReattach('the target did not attach');
  }

  /// Hands the latest frame of the map to Flutter through the target, then
  /// demands the next one. A frame of an [attachment] that a sleep detached
  /// meanwhile presents nothing.
  Future<void> _present(int attachment, RenderFrameResult result) async {
    try {
      if (_disposed || _asleep || attachment != _attachment) return;
      if (!await _target.present(_map) || _disposed) return;
      if (result.mode == RenderMode.full) _owesCompleteFrame = false;
      _recovery.succeeded();
      _showFrame(result);
    } on Object catch (error) {
      debugPrint('maplibre_native: present failed: $error');
    } finally {
      demandFrame();
    }
  }

  /// Hands [frame] to [onFrameShown] once the frame reached Flutter.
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

  /// Detaches the target and releases the map, runtime, and texture.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _pacer.dispose();
    // A frame in presentation is released before the target detaches.
    await _gpuQueue;
    if (!_detached) await _detachQuietly(_target, _map);
    await _map.release();
    await _runtime.release();
    _target.dispose();
  }
}

/// A [RepaintBoundary] that tells whether it has painted, which
/// [MapRenderer.takeSnapshot] needs in every build mode:
/// `debugNeedsPaint` answers that in debug builds alone.
///
/// It is what [RenderRepaintBoundary.toImage] draws. A [Texture] is a
/// repaint boundary already, but its render object is a [RenderBox] with no
/// `toImage`, so a capture needs a boundary that offers one.
class _SnapshotBoundary extends SingleChildRenderObjectWidget {
  const _SnapshotBoundary({super.key, super.child});

  @override
  _RenderSnapshotBoundary createRenderObject(BuildContext context) =>
      _RenderSnapshotBoundary();
}

class _RenderSnapshotBoundary extends RenderRepaintBoundary {
  /// Whether the boundary painted and so holds the layer that
  /// [RenderRepaintBoundary.toImage] draws.
  bool get hasPainted => layer != null;
}
