import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

/// A platform that implements nothing, to test the defaults.
class _BarePlatform extends MapLibrePlatform with MockPlatformInterfaceMixin {}

/// A platform that records the snapshots it takes.
class _SnapshotPlatform extends MapLibrePlatform
    with MockPlatformInterfaceMixin {
  final calls = <(MapStyle, Size, double, Locale, Duration)>[];

  @override
  Future<Uint8List> takeMapSnapshot({
    required MapStyle style,
    required Size size,
    required double pixelRatio,
    required Locale textLanguage,
    required Duration timeout,
    CameraUpdate? camera,
  }) async {
    calls.add((style, size, pixelRatio, textLanguage, timeout));
    return Uint8List.fromList([1, 2, 3]);
  }
}

void main() {
  group('MapLibrePlatform', () {
    final platform = _BarePlatform();

    test('supports nothing by default', () async {
      expect(platform.offlineManagerIsSupported, isFalse);
      expect(platform.createWidgetState, throwsUnsupportedError);
      expect(platform.createOfflineManager, throwsUnsupportedError);
      expect(() => platform.evaluateExpression(1), throwsUnsupportedError);
      expect(
        () => platform.takeMapSnapshot(
          style: MapStyle.demo,
          size: const Size(1, 1),
          pixelRatio: 1,
          textLanguage: const Locale('und'),
          timeout: const Duration(seconds: 1),
        ),
        throwsUnsupportedError,
      );
      // Preloading has nothing to load.
      await platform.preload();
    });
  });

  group('MapSnapshotter', () {
    late _SnapshotPlatform platform;
    setUp(() => MapLibrePlatform.instance = platform = _SnapshotPlatform());

    test('passes the image to the platform', () async {
      final png = await MapSnapshotter.takeSnapshot(
        style: MapStyle.demo,
        size: const Size(30, 20),
        pixelRatio: 2,
        textLanguage: const Locale('de', 'CH'),
        timeout: const Duration(seconds: 5),
      );
      expect(png, [1, 2, 3]);
      expect(platform.calls, [
        (
          MapStyle.demo,
          const Size(30, 20),
          2.0,
          const Locale('de', 'CH'),
          const Duration(seconds: 5),
        ),
      ]);
    });

    test(
      'defaults to the device pixel ratio, the platform locale and 30 s',
      () async {
        await MapSnapshotter.takeSnapshot(
          style: MapStyle.demo,
          size: const Size(30, 20),
        );
        final dispatcher = PlatformDispatcher.instance;
        expect(
          platform.calls.single.$3,
          dispatcher.implicitView!.devicePixelRatio,
        );
        expect(platform.calls.single.$4, dispatcher.locale);
        expect(platform.calls.single.$5, const Duration(seconds: 30));
      },
    );

    test('rejects an empty size, an invalid pixel ratio and timeout', () {
      for (final size in [Size.zero, const Size(10, double.infinity)]) {
        expect(
          () => MapSnapshotter.takeSnapshot(style: MapStyle.demo, size: size),
          throwsArgumentError,
        );
      }
      for (final pixelRatio in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => MapSnapshotter.takeSnapshot(
            style: MapStyle.demo,
            size: const Size(10, 10),
            pixelRatio: pixelRatio,
          ),
          throwsArgumentError,
        );
      }
      for (final timeout in [Duration.zero, const Duration(seconds: -1)]) {
        expect(
          () => MapSnapshotter.takeSnapshot(
            style: MapStyle.demo,
            size: const Size(10, 10),
            timeout: timeout,
          ),
          throwsArgumentError,
        );
      }
      expect(platform.calls, isEmpty);
    });
  });

  group('MapLibreLog', () {
    const message = MapLogMessage(
      severity: MapLogSeverity.error,
      category: MapLogCategory.render,
      message: 'lost the device',
    );

    tearDown(() => MapLibreLog.onMessage = null);

    test('passes messages to the callback, and none without one', () {
      MapLibreLog.log(message);
      final received = <MapLogMessage>[];
      MapLibreLog.onMessage = received.add;
      MapLibreLog.log(message);
      expect(received, [message]);
    });

    test('notifies the platforms only of a new callback', () {
      var changes = 0;
      void listener() => changes++;
      MapLibreLog.changes.addListener(listener);
      addTearDown(() => MapLibreLog.changes.removeListener(listener));
      void callback(MapLogMessage _) {}
      MapLibreLog.onMessage = callback;
      MapLibreLog.onMessage = callback;
      expect(changes, 1);
      expect(MapLibreLog.onMessage, callback);
      MapLibreLog.onMessage = null;
      expect(changes, 2);
    });

    test('reports an error of the callback instead of throwing it', () {
      final errors = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = onError);
      MapLibreLog.onMessage = (_) => throw StateError('app bug');
      MapLibreLog.log(message);
      expect(errors.single.exception, isA<StateError>());
      expect(errors.single.library, 'maplibre');
      expect(
        errors.single.context.toString(),
        contains('while handling a map log message'),
      );
    });
  });

  group('RasterDemSource', () {
    test('reads back each encoding', () {
      for (final (name, encoding) in [
        ('terrarium', const RasterDemTerrariumEncoding()),
        ('mapbox', const RasterDemMapboxEncoding()),
      ]) {
        final source = RasterDemSource.tiles(
          id: 'dem',
          tiles: const ['https://example.com/{z}/{x}/{y}.png'],
          encoding: encoding,
        );
        final json = source.toJson();
        expect(json['encoding'], name);
        final read = Source.fromJson('dem', json) as RasterDemSource;
        expect(read.encoding.runtimeType, encoding.runtimeType);
      }
    });

    test('reads back the factors of a custom encoding', () {
      const source = RasterDemSource.url(
        id: 'dem',
        url: 'https://example.com/tiles.json',
        encoding: RasterDemCustomEncoding(
          redFactor: 6553.6,
          greenFactor: 25.6,
          blueFactor: 0.1,
          baseShift: -10000,
        ),
      );
      final json = source.toJson();
      expect(json, containsPair('encoding', 'custom'));
      expect(json, containsPair('redFactor', 6553.6));
      expect(json, containsPair('greenFactor', 25.6));
      expect(json, containsPair('blueFactor', 0.1));
      expect(json, containsPair('baseShift', -10000));
      final read = Source.fromJson('dem', json) as RasterDemSourceUrl;
      expect(read.url, 'https://example.com/tiles.json');
      final encoding = read.encoding as RasterDemCustomEncoding;
      expect(encoding.redFactor, 6553.6);
      expect(encoding.greenFactor, 25.6);
      expect(encoding.blueFactor, 0.1);
      expect(encoding.baseShift, -10000);
    });

    test('takes the defaults of the spec for missing factors', () {
      final read = Source.fromJson('dem', {
        'type': 'raster-dem',
        'tiles': ['https://example.com/{z}/{x}/{y}.png'],
        'encoding': 'custom',
        'redFactor': 2,
      }) as RasterDemSourceTiles;
      expect(read.tiles, ['https://example.com/{z}/{x}/{y}.png']);
      final encoding = read.encoding as RasterDemCustomEncoding;
      expect(encoding.redFactor, 2);
      expect(encoding.greenFactor, 1);
      expect(encoding.blueFactor, 1);
      expect(encoding.baseShift, 0);
    });
  });
}
