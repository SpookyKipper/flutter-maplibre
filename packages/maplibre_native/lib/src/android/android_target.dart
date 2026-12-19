import 'package:maplibre_native/src/android/android_plugin.dart';
import 'package:maplibre_native/src/frame_target.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';

/// Creates the target of an Android map, which presents to the window of a
/// Flutter SurfaceProducer texture's Surface on the map's core worker,
/// through an OpenGL ES device that the C library creates; see `android.md`.
FrameTarget createAndroidTarget(LogicalExtent extent) {
  AndroidPlugin.initialize();
  return _SurfaceTarget(extent);
}

/// The OpenGL ES device that every map renders with, which lives as long as
/// the process. Vulkan would work too, but OpenGL ES runs on every device that
/// Flutter supports; see `android.md`.
final GpuDeviceHandle _device = GpuDeviceHandle.create(
  options: GpuDeviceOptions(backend: RenderBackend.openGl),
);

/// The OpenGL ES device that every map renders with. Initializes the C
/// library first.
GpuDeviceHandle androidGpuDevice() {
  AndroidPlugin.initialize();
  return _device;
}

/// A sleeping map keeps presenting to the Surface, so this target neither
/// releases nor restores it: a new window target on OpenGL ES gets a new
/// renderer, which drops the label placement; see `android.md`.
final class _SurfaceTarget extends FrameTarget {
  _SurfaceTarget(LogicalExtent extent) {
    final (width, height) = physicalSize(extent);
    _texture = AndroidPlugin.createSurfaceTexture(
      width,
      height,
      onSurfaceAvailable: _onSurfaceAvailable,
      onSurfaceCleanup: _onSurfaceCleanup,
    );
  }

  late final SurfaceTexture _texture;

  /// The map while the target is attached to it, or null once it detached.
  MapHandle? _map;

  /// Whether the Surface accepts frames: false from [_onSurfaceCleanup] until
  /// [_onSurfaceAvailable].
  var _surfaceAvailable = true;

  @override
  int get textureId => _texture.textureId;

  @override
  bool get acceptsFrames => _surfaceAvailable;

  @override
  Future<void> attach(MapHandle map, LogicalExtent extent, Wake frameWake) {
    _map = map;
    return AndroidPlugin.withWindow(
      textureId,
      (window) => map.attachTarget(
        _windowTarget(extent, window),
        attachOptions(frameWake),
        device: androidGpuDevice(),
      ),
    );
  }

  /// Sizes the SurfaceProducer's buffers and the map. Flutter may hand out a
  /// new Surface for the new size, which the map then moves to. A new target
  /// carries only the logical size, so the map is resized after the move
  /// too, which sets the scale factor.
  @override
  Future<void> resize(MapHandle map, LogicalExtent extent) async {
    final (width, height) = physicalSize(extent);
    if (AndroidPlugin.resizeSurfaceTexture(textureId, width, height)) {
      await _setSurface(map, extent);
    }
    await map.resize(extent);
  }

  /// The map presented the frame to the Surface, and Flutter takes the
  /// newest image there.
  @override
  Future<bool> present(MapHandle map) async => true;

  /// Moves [map] to the texture's current Surface.
  Future<void> _setSurface(MapHandle map, LogicalExtent extent) =>
      AndroidPlugin.withWindow(
        textureId,
        (window) => map.setTarget(_windowTarget(extent, window)),
      );

  /// The render target of the Surface's [window] at [extent].
  static RenderTarget _windowTarget(
    LogicalExtent extent,
    NativePointer window,
  ) => RenderTarget.androidWindow(
    AndroidWindowTarget(logicalSize: logicalSize(extent), window: window),
  );

  /// The Surface callbacks act on the map while the target is attached when
  /// their turn on the GPU queue comes, so none reaches a detached one.
  @override
  Future<void> detach(MapHandle map) {
    if (identical(map, _map)) _map = null;
    return super.detach(map);
  }

  /// The Surface goes away: the map lets go of it, and frames pause until
  /// it is back. The map keeps its own reference to the window, so a frame
  /// in flight finishes.
  ///
  /// Flutter keeps the Surface of a SurfaceProducer with the `manual`
  /// lifecycle, which `createSurfaceProducer()` gives, also while the app is
  /// in the background: it calls this only for a `resetInBackground` one,
  /// when Android asks the app to trim memory. Here it is a guard.
  void _onSurfaceCleanup() {
    _surfaceAvailable = false;
    final host = this.host;
    if (host == null || host.disposed) return;
    host.onGpuQueue(() async {
      await _map?.releaseTarget();
    }).ignore();
  }

  /// The Surface is back, maybe as a new one: the map presents to it and
  /// rendering resumes. While the map is detached, the next [attach] takes
  /// the current Surface.
  void _onSurfaceAvailable() {
    final host = this.host;
    if (host == null || host.disposed) return;
    host.onGpuQueue(() async {
      if (host.disposed) return;
      if (_map case final map?) {
        await _setSurface(map, host.extent);
      }
      _surfaceAvailable = true;
      host.demandFrame();
    }).ignore();
  }

  /// The map detached, so nothing presents to the surface anymore.
  @override
  void dispose() {
    AndroidPlugin.disposeTexture(_texture);
  }
}
