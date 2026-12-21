import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/frame_target.dart';
import 'package:maplibre_native/src/map_renderer.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLibreLog, MapLogCategory, MapLogMessage, MapLogSeverity;

/// A target that renders offscreen, without a Flutter texture, whose next
/// attach or restore fails while [failAttach] is set and whose detach waits
/// for [holdDetach].
final class _OffscreenTarget extends FrameTarget {
  bool failAttach = false;
  Completer<void>? holdDetach;
  int attached = 0;
  int detached = 0;
  int released = 0;
  int restored = 0;
  int texturesReleased = 0;
  int texturesRestored = 0;
  bool disposed = false;

  @override
  int get textureId => 0;

  @override
  Future<void> attach(MapHandle map, LogicalExtent extent, Wake frameWake) {
    if (failAttach) throw StateError('the GPU is gone');
    attached++;
    return map.attachTarget(
      RenderTarget.offscreen(OffscreenTarget(logicalSize: logicalSize(extent))),
      attachOptions(frameWake),
    );
  }

  @override
  Future<void> resize(MapHandle map, LogicalExtent extent) =>
      map.resize(extent);

  @override
  Future<bool> present(MapHandle map) async => true;

  @override
  Future<void> release(MapHandle map) async => released++;

  @override
  Future<void> restore(MapHandle map, LogicalExtent extent) async {
    if (failAttach) throw StateError('the GPU is gone');
    restored++;
  }

  @override
  Future<void> detach(MapHandle map) async {
    detached++;
    await holdDetach?.future;
    return super.detach(map);
  }

  @override
  void releaseTexture() => texturesReleased++;

  @override
  void restoreTexture() => texturesRestored++;

  @override
  void dispose() => disposed = true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory cache;
  setUpAll(() {
    cache = Directory.systemTemp.createTempSync('maplibre_native_test');
    // The runtime caches in the app's support directory.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => cache.path,
        );
  });
  tearDownAll(() => cache.deleteSync(recursive: true));

  Future<(MapRenderer, _OffscreenTarget)> create() async {
    final target = _OffscreenTarget();
    final renderer = await MapRenderer.create(
      extent: const LogicalExtent(width: 64, height: 64, scaleFactor: 1),
      localIdeographs: false,
      setUp: (map) => map.setStyle(
        const JsonDocument.text({
          'version': 8,
          'sources': <String, Object?>{},
          'layers': [
            {'id': 'background', 'type': 'background'},
          ],
        }),
      ),
      createTarget: (_) => target,
    );
    addTearDown(renderer.dispose);
    return (renderer, target);
  }

  /// Waits until the sleeps and wakes asked for so far are settled.
  Future<void> settled(MapRenderer renderer) =>
      renderer.onGpuQueue(() async {});

  /// Waits until the map renders at [extent].
  Future<void> rendersAt(MapRenderer renderer, LogicalExtent extent) async {
    final deadline = DateTime.now().add(const Duration(seconds: 10));
    var shown = renderer.map.getSnapshot().view.extent;
    while (shown != extent) {
      if (DateTime.now().isAfter(deadline)) {
        fail('The map never rendered at $extent, last: $shown');
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
      shown = renderer.map.getSnapshot().view.extent;
    }
  }

  test('a resize sets the scale factor', () async {
    final (renderer, _) = await create();
    const extent = LogicalExtent(width: 32, height: 48, scaleFactor: 2);
    renderer.resize(extent);
    await settled(renderer);
    await rendersAt(renderer, extent);
  });

  test(
    'a woken map renders at the scale factor of a resize while asleep',
    () async {
      final (renderer, target) = await create();
      renderer.setAsleep(asleep: true);
      await settled(renderer);
      const extent = LogicalExtent(width: 32, height: 48, scaleFactor: 2);
      renderer
        ..resize(extent)
        ..setAsleep(asleep: false);
      await settled(renderer);
      expect(renderer.attached, isTrue);
      expect(target.restored, 1);
      await rendersAt(renderer, extent);
    },
  );

  test('a logical resize while asleep reaches the woken map', () async {
    final (renderer, _) = await create();
    renderer.setAsleep(asleep: true);
    await settled(renderer);
    const extent = LogicalExtent(width: 48, height: 32, scaleFactor: 1);
    renderer
      ..resize(extent)
      ..setAsleep(asleep: false);
    await settled(renderer);
    expect(renderer.map.getSnapshot().view.extent, extent);
  });

  test('a failed wake is logged, and the next wake tries again', () async {
    final messages = <MapLogMessage>[];
    MapLibreLog.onMessage = messages.add;
    addTearDown(() => MapLibreLog.onMessage = null);
    final (renderer, target) = await create();

    renderer.setAsleep(asleep: true);
    await settled(renderer);
    // The map keeps its target while it sleeps.
    expect(renderer.attached, isTrue);
    expect(target.released, 1);
    expect(target.texturesReleased, 1);

    target.failAttach = true;
    renderer.setAsleep(asleep: false);
    await settled(renderer);
    expect(renderer.attached, isFalse);
    expect(
      messages.where(
        (m) =>
            m.severity == MapLogSeverity.error &&
            m.category == MapLogCategory.setup,
      ),
      // Giving the target back fails, and so does the attach after it.
      [
        for (final step in ['giving the target back', 'waking the map'])
          isA<MapLogMessage>().having(
            (m) => m.message,
            'message',
            allOf(contains(step), contains('the GPU is gone')),
          ),
      ],
    );
    // The failed wake detached the target, and gave up the texture it got.
    expect(target.detached, 2);
    expect(target.texturesRestored, 1);
    expect(target.texturesReleased, 2);

    target.failAttach = false;
    renderer.setAsleep(asleep: false);
    await settled(renderer);
    expect(renderer.attached, isTrue);
    // The next wake attaches the target anew.
    expect(target.attached, 2);
    expect(target.restored, 0);
    expect(target.texturesRestored, 2);
  });

  test('the last of several quick calls wins', () async {
    final (renderer, target) = await create();
    renderer
      ..setAsleep(asleep: true)
      ..setAsleep(asleep: false)
      ..setAsleep(asleep: true);
    await settled(renderer);
    expect(target.released, 1);
    expect(target.restored, 0);

    renderer
      ..setAsleep(asleep: false)
      ..setAsleep(asleep: true)
      ..setAsleep(asleep: false);
    await settled(renderer);
    expect(renderer.attached, isTrue);
    expect(target.released, 1);
    expect(target.restored, 1);
    expect(target.attached, 1);
    expect(target.detached, 0);
  });

  test('a sleeping map still answers queries', () async {
    final (renderer, _) = await create();
    renderer.setAsleep(asleep: true);
    await settled(renderer);
    expect(await renderer.queryFrame((map) async => map), isNotNull);
  });

  test('disposes while asleep', () async {
    final (renderer, target) = await create();
    renderer.setAsleep(asleep: true);
    await settled(renderer);
    expect(
      await renderer.queryRenderedFeatures(
        const RenderedQueryGeometry.point(ScreenPoint(x: 32, y: 32)),
      ),
      isEmpty,
    );
    await renderer.dispose();
    expect(target.released, 1);
    expect(target.detached, 1);
    expect(target.disposed, isTrue);
  });

  /// Fails rendering from outside the renderer: the map loses its target,
  /// so the next frame demand throws, which starts a recovery.
  Future<void> failRendering(
    MapRenderer renderer,
    _OffscreenTarget target,
  ) async {
    final detached = target.detached;
    await renderer.map.detachTarget();
    final deadline = DateTime.now().add(const Duration(seconds: 5));
    while (target.detached == detached) {
      if (DateTime.now().isAfter(deadline)) fail('No recovery started');
      renderer.demandFrame();
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('a render failure attaches the target again', () async {
    final messages = <MapLogMessage>[];
    MapLibreLog.onMessage = messages.add;
    addTearDown(() => MapLibreLog.onMessage = null);
    final (renderer, target) = await create();
    renderer.start();
    await failRendering(renderer, target);
    await settled(renderer);
    expect(target.attached, 2);
    expect(renderer.attached, isTrue);
    expect(
      messages.map((message) => message.message),
      contains(contains('attaching the target again')),
    );
  });

  test('a sleep asked for during a recovery is kept', () async {
    final (renderer, target) = await create();
    renderer.start();
    final hold = target.holdDetach = Completer<void>();
    await failRendering(renderer, target);
    // The app goes to the background while the recovery detaches.
    renderer.setAsleep(asleep: true);
    hold.complete();
    await settled(renderer);
    expect(renderer.attached, isFalse);
    expect(target.attached, 1);
    renderer.setAsleep(asleep: false);
    await settled(renderer);
    expect(renderer.attached, isTrue);
  });

  /// The frames that [renderer] shows during a two second animation.
  Future<int> framesOfAnimation(MapRenderer renderer) async {
    var frames = 0;
    renderer
      ..onFrameShown = ((_) => frames++)
      ..start();
    await renderer.map.updateCamera(
      const CameraUpdate(
        mode: CameraUpdateMode.ease,
        camera: CameraOptions(
          center: LatLng(latitude: 40, longitude: 40),
          zoom: 5,
        ),
        animation: AnimationOptions(durationMs: 2000),
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 2));
    return frames;
  }

  test('renders an animation at most at the frame rate', () async {
    final (renderer, _) = await create();
    // Without pacing, an offscreen map renders thousands of frames per
    // second. The pacer allows a little more than 60, against timer jitter.
    expect(renderer.frameRate, 60);
    final frames = await framesOfAnimation(renderer);
    expect(frames, inInclusiveRange(20, 150));
  });

  test('renders an animation at a lower frame rate', () async {
    final (renderer, _) = await create();
    renderer.frameRate = 10;
    final frames = await framesOfAnimation(renderer);
    expect(frames, inInclusiveRange(5, 30));
  });
}
