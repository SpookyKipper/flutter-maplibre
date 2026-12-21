import 'dart:async';

import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLogCategory;

/// Ring depth of a zero-copy texture: one slot Flutter shows, one MapLibre
/// renders into, and one spare.
const gpuSlotCount = 3;

/// Releases a frame once Flutter and the plugin are done reading it
/// (`GpuSyncKind.cpuComplete`, the default): the plugin copies a frame before
/// it returns, and Flutter left the slots that the plugin reports free.
const _cpuComplete = GpuSync();

/// How often a target that holds frames checks whether Flutter let go of the
/// frames that it replaced, while there are any.
const _recycleInterval = Duration(milliseconds: 4);

/// How long [FrameTarget.detach] waits for the map to leave
/// [RenderState.detaching] after the detach completed. It usually takes a
/// few milliseconds; longer means the detach hangs.
const _detachSettleTimeout = Duration(seconds: 2);

/// How often [FrameTarget.detach] checks whether the map left
/// [RenderState.detaching], short as an attach waits for it.
const _detachSettlePoll = Duration(milliseconds: 1);

/// The logical size of [extent], without its scale factor, which belongs to
/// the map.
LogicalSize logicalSize(LogicalExtent extent) =>
    LogicalSize(width: extent.width, height: extent.height);

/// The device pixel size of [extent].
(int, int) physicalSize(LogicalExtent extent) => (
  (extent.width * extent.scaleFactor).round().clamp(1, 16384),
  (extent.height * extent.scaleFactor).round().clamp(1, 16384),
);

/// What a [FrameTarget] needs of the renderer that owns it.
abstract interface class FrameTargetHost {
  /// Whether the renderer was disposed.
  bool get disposed;

  /// The extent the map renders at.
  LogicalExtent get extent;

  /// Runs [action] after every earlier frame presentation and target change.
  Future<T> onGpuQueue<T>(Future<T> Function() action);

  /// Asks for the map's next frame.
  void demandFrame();
}

/// How the frames of one map reach Flutter: the Flutter texture, the render
/// target the map draws into, and the plugin calls that hand each frame
/// over. Each platform has its own.
///
/// The renderer calls [present], [resize] and [detach] on its GPU queue,
/// one at a time.
abstract base class FrameTarget {
  /// The renderer that owns this target, once it exists.
  FrameTargetHost? host;

  /// The Flutter texture id to show in a `Texture` widget.
  int get textureId;

  /// Whether frames reach Flutter without a CPU copy.
  bool get isZeroCopy => true;

  /// The frame demand flags of the map. A demand renders only a newer map
  /// update, and waits for one when there is none yet.
  FrameDemandFlag get demandFlags => FrameDemandFlag.waitForUpdate;

  /// Whether the target takes frames now. A target can stop taking them for
  /// a while, as Android does while the app is in the background.
  bool get acceptsFrames => true;

  /// The options of the attach, which renders on the map's core worker and
  /// wakes the renderer through [frameWake].
  RenderAttachOptions attachOptions(Wake frameWake) => RenderAttachOptions(
    driver: RenderDriverKind.coreWorker,
    frameWake: frameWake,
  );

  /// Attaches this target to [map], with [attachOptions]. When this throws,
  /// the renderer detaches the map and disposes the target.
  Future<void> attach(MapHandle map, LogicalExtent extent, Wake frameWake);

  /// Sizes the target and the map to [extent].
  Future<void> resize(MapHandle map, LogicalExtent extent);

  /// Hands the frame that [map] rendered last to Flutter. Returns false when
  /// there was none to hand over.
  Future<bool> present(MapHandle map);

  /// Lets [map] stop rendering into the target while it sleeps, and keeps
  /// the map's render session; see `MapRenderer.setAsleep`. Targets whose
  /// textures the map allocates have it free them. The others keep the
  /// target attached, as the map renders nothing asleep.
  Future<void> release(MapHandle map) async {}

  /// Gives the target back to [map] at [extent] after [release].
  Future<void> restore(MapHandle map, LogicalExtent extent) async {}

  /// Gives up the Flutter texture while the map sleeps, once the target was
  /// released or detached, where the platform keeps memory for it; see
  /// `MapRenderer.setAsleep`. The other targets keep their texture.
  void releaseTexture() {}

  /// Gets a texture for the next [restore] or [attach] after
  /// [releaseTexture], under a new [textureId] where the texture went.
  void restoreTexture() {}

  /// Detaches the target from [map]. A core-worker target detaches off the
  /// UI thread, and the returned future completes once no library thread
  /// touches the target's graphics objects anymore, and the map can take a
  /// new target.
  ///
  /// A detach can complete, or fail as the target already left, while the
  /// map still reports [RenderState.detaching], and an attach then fails as
  /// the map still has a target, so this waits for that state to end, and logs a
  /// detach that doesn't end; see
  /// `.agents/decisions/ffi-gaps.md`.
  Future<void> detach(MapHandle map) async {
    try {
      await map.detachTarget();
    } finally {
      final settling = Stopwatch()..start();
      while (map.getRenderSnapshot().state == RenderState.detaching) {
        if (settling.elapsed >= _detachSettleTimeout) {
          logError(
            MapLogCategory.setup,
            'the map still detaches its target after '
            '${_detachSettleTimeout.inSeconds} s',
          );
          break;
        }
        await Future<void>.delayed(_detachSettlePoll);
      }
    }
  }

  /// Releases the texture once the map and runtime are closed.
  void dispose();
}

/// A target whose texture shows a ring of [gpuSlotCount] images that the
/// map renders into, as on Windows, Linux, iOS, and macOS. The C library
/// allocates the ring and exports it as [exportKind], on [device] or,
/// without one, on a device of the map's own. A resize has the map allocate
/// a new ring, which [ring] counts, so the plugin knows when the
/// images of a slot change.
///
/// Where the plugin copies each finished frame on the GPU before
/// [presentFrame] returns (Windows), the frame is released right after. Where
/// Flutter samples the frame's image itself (Linux, iOS, macOS;
/// [holdsFrames]), the frame on screen stays acquired, so MapLibre renders
/// into the other images, and each frame it replaced is released once
/// [slotInUse] reports its slot free.
abstract base class RingTarget extends FrameTarget {
  /// Creates a target for the plugin texture [textureId].
  RingTarget(this.textureId, [this.device]);

  @override
  final int textureId;

  /// The device the map renders on.
  final GpuDeviceHandle? device;

  /// How the ring shares its images with the plugin.
  GpuExportKindFlag get exportKind;

  /// The kind of texture that [presentFrame] reads of each frame.
  AcquiredFrameTextureKind get textureKind;

  /// The number of the map's current ring.
  int ring = 0;

  /// Whether Flutter samples the presented image itself, so that a frame
  /// stays acquired while its slot is in use.
  bool get holdsFrames;

  /// The acquired frames by slot, oldest first. The last one is on screen.
  final _held = <(int, AcquiredFrameHandle)>[];

  Timer? _recycler;

  /// Hands [texture], the [textureKind] texture of the frame that [info]
  /// describes, to Flutter.
  void presentFrame(ScopedAcquiredFrameTexture texture, AcquiredFrameInfo info);

  /// Whether Flutter may still sample [slot]. Only asked when [holdsFrames].
  bool slotInUse(int slot) => false;

  /// Has the plugin unregister the texture.
  void disposeTexture();

  /// The ring that the map allocates at [extent].
  RenderTarget _ring(LogicalExtent extent) => RenderTarget.exportedRing(
    ExportedRingTarget(
      logicalSize: logicalSize(extent),
      textureCount: gpuSlotCount,
      exportKinds: exportKind,
    ),
  );

  /// Frames are complete on the GPU once acquired, so the plugin can copy or
  /// sample them without waiting.
  @override
  Future<void> attach(MapHandle map, LogicalExtent extent, Wake frameWake) =>
      map.attachTarget(
        _ring(extent),
        RenderAttachOptions(
          driver: RenderDriverKind.coreWorker,
          producerSyncKinds: GpuSyncKindFlag.cpuComplete,
          frameWake: frameWake,
        ),
        device: device,
      );

  /// The held frames go first, so the old ring is freed. Flutter keeps
  /// showing the old ring's image until a frame of the new one arrives.
  @override
  Future<void> resize(MapHandle map, LogicalExtent extent) async {
    _releaseHeld(all: true);
    await map.resize(extent);
    ring++;
  }

  /// The frame's GPU writes completed before it became acquirable, so the
  /// plugin can copy or sample it once [presentFrame] returns.
  @override
  Future<bool> present(MapHandle map) async {
    _releaseHeld();
    final frame = map.acquireFrame();
    if (frame == null) return false;
    final int slot;
    try {
      final info = frame.getInfo();
      slot = info.slot;
      frame.withTexture(textureKind, (texture) => presentFrame(texture, info));
    } on Object {
      frame.release(_cpuComplete);
      rethrow;
    }
    if (!holdsFrames) {
      frame.release(_cpuComplete);
      return true;
    }
    _held.add((slot, frame));
    _scheduleRecycle();
    return true;
  }

  /// Releases the replaced frames whose slots Flutter no longer samples, or
  /// every held frame when [all] is set.
  void _releaseHeld({bool all = false}) {
    if (_held.isEmpty) return;
    final keep = <(int, AcquiredFrameHandle)>[];
    for (final (index, held) in _held.indexed) {
      final (slot, frame) = held;
      final onScreen = index == _held.length - 1;
      if (all || (!onScreen && !slotInUse(slot))) {
        frame.release(_cpuComplete);
      } else {
        keep.add(held);
      }
    }
    _held
      ..clear()
      ..addAll(keep);
  }

  /// Checks for released slots while every slot is held, as MapLibre then
  /// waits for a free slot to render the next frame. With a slot free, the
  /// next present releases what it can, and an idle map polls nothing.
  void _scheduleRecycle() {
    if (_recycler != null || _held.length < gpuSlotCount) return;
    _recycler = Timer.periodic(_recycleInterval, (timer) {
      if (host?.disposed ?? true) {
        timer.cancel();
        _recycler = null;
        return;
      }
      host!.onGpuQueue(() async => _releaseHeld()).ignore();
      if (_held.length < gpuSlotCount) {
        timer.cancel();
        _recycler = null;
      }
    });
  }

  /// The map frees the ring's textures and keeps its render session. The
  /// held frames go first, as the map frees only a ring with no acquired
  /// frame.
  @override
  Future<void> release(MapHandle map) {
    _letGoOfRing();
    return map.releaseTarget();
  }

  /// The map allocates a new ring at [extent], the next ring's number.
  @override
  Future<void> restore(MapHandle map, LogicalExtent extent) =>
      map.setTarget(_ring(extent));

  /// The next attach allocates a ring of its own.
  @override
  Future<void> detach(MapHandle map) {
    _letGoOfRing();
    return super.detach(map);
  }

  /// Releases every held frame and stops the recycling, so the map can
  /// free the ring, whose successor gets the next number.
  void _letGoOfRing() {
    _recycler?.cancel();
    _recycler = null;
    _releaseHeld(all: true);
    ring++;
  }

  /// The map no longer touches the ring.
  @override
  void dispose() => disposeTexture();
}
