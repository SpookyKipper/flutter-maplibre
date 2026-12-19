import 'package:maplibre_native/src/darwin/darwin_plugin.dart';
import 'package:maplibre_native/src/frame_target.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';

/// Creates the target of an iOS or macOS map, which renders on the map's
/// core worker through Metal into a ring of BGRA8 IOSurfaces that the C
/// library allocates. Flutter samples the surface of the frame on screen
/// directly, without a copy.
FrameTarget createDarwinTarget() =>
    _IoSurfaceRingTarget(DarwinPlugin.createGpuTexture());

/// The device that every map renders with: none, so the C library picks
/// the system's Metal device.
const GpuDeviceHandle? darwinGpuDevice = null;

/// Flutter samples the surface of the frame on screen directly, so frames
/// are held until their slots are free.
final class _IoSurfaceRingTarget extends RingTarget {
  _IoSurfaceRingTarget(int textureId)
    : _textureId = textureId,
      super(textureId, darwinGpuDevice);

  /// The registered texture, which changes when the map wakes.
  int _textureId;

  /// Whether [textureId] is registered with Flutter.
  var _registered = true;

  @override
  int get textureId => _textureId;

  @override
  bool get holdsFrames => true;

  @override
  GpuExportKindFlag get exportKind => GpuExportKindFlag.ioSurface;

  @override
  AcquiredFrameTextureKind get textureKind =>
      AcquiredFrameTextureKind.ioSurface;

  @override
  void presentFrame(
    ScopedAcquiredFrameTexture texture,
    AcquiredFrameInfo info,
  ) {
    final value = switch (texture) {
      ScopedAcquiredFrameTextureIoSurface(:final value) => value,
      _ => throw StateError('The target asked for an IOSurface, got $texture'),
    };
    DarwinPlugin.presentGpuTexture(
      textureId,
      ring: ring,
      slot: info.slot,
      surface: value.surface.address,
    );
  }

  @override
  bool slotInUse(int slot) => DarwinPlugin.slotInUse(textureId, slot);

  /// Unregisters the texture, as Flutter keeps every surface it sampled
  /// while the texture is registered; see `apple.md`.
  @override
  void releaseTexture() => disposeTexture();

  /// Registers a new texture for the next attach.
  @override
  void restoreTexture() {
    if (_registered) return;
    _textureId = DarwinPlugin.createGpuTexture();
    _registered = true;
  }

  @override
  void disposeTexture() {
    if (!_registered) return;
    _registered = false;
    DarwinPlugin.disposeTexture(textureId);
  }
}
