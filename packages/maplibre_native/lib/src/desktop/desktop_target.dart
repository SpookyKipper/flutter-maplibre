import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:maplibre_native/src/desktop/desktop_plugin.dart';
import 'package:maplibre_native/src/frame_target.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';

/// The Vulkan device on Flutter's GPU that every map renders with, which
/// lives as long as the process, or why there is none.
final (GpuDeviceHandle?, String?) _gpuDevice = _createGpuDevice();

/// The Vulkan device on Flutter's GPU that every map renders with, or null
/// where Flutter's GPU has none, so the C library picks a device.
GpuDeviceHandle? get desktopGpuDevice => _gpuDevice.$1;

(GpuDeviceHandle?, String?) _createGpuDevice() {
  final (id, unavailable) = DesktopPlugin.gpuId();
  if (id == null) return (null, unavailable);
  try {
    return (
      GpuDeviceHandle.create(
        options: Platform.isWindows
            ? GpuDeviceOptions(backend: RenderBackend.vulkan, adapterLuid: id)
            : GpuDeviceOptions(backend: RenderBackend.vulkan, adapterUuid: id),
      ),
      null,
    );
  } on MaplibreException catch (error) {
    return (null, "no Vulkan device on Flutter's GPU: $error");
  }
}

/// Creates the target of a Windows or Linux map, which renders through Vulkan
/// on the map's core worker, on the GPU that Flutter renders on.
///
/// The map renders into a ring of images that the C library allocates
/// and Flutter's graphics API shares, without a CPU copy: DXGI shared
/// textures on Windows, and images whose memory OpenGL imports on Linux.
/// Where the GPU can't share them, each frame is read back as RGBA8 into a
/// pixel buffer texture.
FrameTarget createDesktopTarget() {
  final (target, unavailable) = _zeroCopyTarget();
  if (target != null) return target;
  debugPrint(
    'maplibre_native: zero-copy textures are unavailable '
    '($unavailable), falling back to CPU readback.',
  );
  return _PixelBufferTarget(DesktopPlugin.createPixelTexture());
}

(FrameTarget?, String?) _zeroCopyTarget() {
  final (device, unavailable) = _gpuDevice;
  if (device == null) return (null, unavailable);
  final kind = Platform.isWindows
      ? GpuExportKindFlag.dxgiSharedHandle
      : GpuExportKindFlag.opaqueFd;
  if (!device.getCapabilities().exportKinds.contains(kind)) {
    return (null, "Flutter's GPU can't export the ring to Flutter");
  }
  final (id, error) = Platform.isWindows
      ? DesktopPlugin.createSharedTexture()
      : DesktopPlugin.createGpuTexture();
  if (id == null) return (null, error);
  return (
    Platform.isWindows
        ? _DxgiRingTarget(id, device)
        : _GlRingTarget(id, device),
    null,
  );
}

/// A ring of images on [device] that the plugin texture [textureId] shows.
abstract base class _DesktopRingTarget extends RingTarget {
  _DesktopRingTarget(super.textureId, GpuDeviceHandle super.device);

  @override
  void disposeTexture() => DesktopPlugin.disposeTexture(textureId);
}

/// A ring of DXGI shared textures. Each frame is copied on the GPU into the
/// texture Flutter shows before it is released.
final class _DxgiRingTarget extends _DesktopRingTarget {
  _DxgiRingTarget(super.textureId, super.device);

  @override
  bool get holdsFrames => false;

  @override
  GpuExportKindFlag get exportKind => GpuExportKindFlag.dxgiSharedHandle;

  @override
  AcquiredFrameTextureKind get textureKind =>
      AcquiredFrameTextureKind.dxgiSharedTexture;

  @override
  void presentFrame(
    ScopedAcquiredFrameTexture texture,
    AcquiredFrameInfo info,
  ) {
    final value = switch (texture) {
      ScopedAcquiredFrameTextureDxgiSharedTexture(:final value) => value,
      _ => throw StateError(
        'The target asked for a DXGI shared texture, got $texture',
      ),
    };
    DesktopPlugin.presentSharedTexture(
      textureId,
      ring: ring,
      slot: info.slot,
      handle: value.handle.address,
    );
  }
}

/// A ring of Vulkan images whose memory Flutter's OpenGL context imports and
/// samples, so frames are held until their slots are free.
final class _GlRingTarget extends _DesktopRingTarget {
  _GlRingTarget(super.textureId, super.device);

  @override
  bool get holdsFrames => true;

  @override
  GpuExportKindFlag get exportKind => GpuExportKindFlag.opaqueFd;

  @override
  AcquiredFrameTextureKind get textureKind => AcquiredFrameTextureKind.opaqueFd;

  @override
  void presentFrame(
    ScopedAcquiredFrameTexture texture,
    AcquiredFrameInfo info,
  ) {
    final value = switch (texture) {
      ScopedAcquiredFrameTextureOpaqueFd(:final value) => value,
      _ => throw StateError('The target asked for an opaque fd, got $texture'),
    };
    DesktopPlugin.presentGpuTexture(
      textureId,
      ring: ring,
      slot: info.slot,
      fd: value.fd,
      size: value.allocationSize,
      dedicated: value.dedicated,
      width: info.width,
      height: info.height,
    );
  }

  @override
  bool slotInUse(int slot) => DesktopPlugin.slotInUse(textureId, slot);
}

/// An offscreen target whose frames are read back to the CPU into a pixel
/// buffer texture, where the GPU can't share memory with Flutter.
final class _PixelBufferTarget extends FrameTarget {
  _PixelBufferTarget(this.textureId);

  @override
  final int textureId;

  @override
  bool get isZeroCopy => false;

  @override
  Future<void> attach(MapHandle map, LogicalExtent extent, Wake frameWake) =>
      map.attachTarget(
        RenderTarget.offscreen(
          OffscreenTarget(logicalSize: logicalSize(extent)),
        ),
        attachOptions(frameWake),
        device: desktopGpuDevice,
      );

  @override
  Future<void> resize(MapHandle map, LogicalExtent extent) =>
      map.resize(extent);

  @override
  Future<bool> present(MapHandle map) async {
    final image = await map.readTexture();
    DesktopPlugin.updatePixelTexture(
      textureId,
      width: image.info.width,
      height: image.info.height,
      stride: image.info.stride,
      pixels: image.data,
    );
    return true;
  }

  @override
  void dispose() => DesktopPlugin.disposeTexture(textureId);
}
