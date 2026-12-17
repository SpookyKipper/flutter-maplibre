import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

void main() {
  tearDown(MapLibreNetwork.reset);

  group('RequestChange', () {
    test('compares by value', () {
      const a = RequestChange(url: 'https://a.org', headers: {'A': '1'});
      expect(a, const RequestChange(url: 'https://a.org', headers: {'A': '1'}));
      expect(
        a.hashCode,
        RequestChange(
          url: 'https://a.org',
          headers: Map.of({'A': '1'}),
        ).hashCode,
      );
      expect(a, isNot(const RequestChange(headers: {'A': '1'})));
      expect(a, isNot(const RequestChange(url: 'https://a.org')));
    });
  });

  group('MapLibreNetwork', () {
    test('has no transform and is online by default', () async {
      expect(MapLibreNetwork.requestTransform, isNull);
      expect(MapLibreNetwork.offline, isFalse);
      expect(
        await MapLibreNetwork.transformRequest('https://a.org', .style),
        isNull,
      );
    });

    test('transforms requests, also asynchronously', () async {
      MapLibreNetwork.requestTransform = (url, kind) async {
        await Future<void>.delayed(Duration.zero);
        return kind == .tile
            ? RequestChange(url: '$url?key=1', headers: const {'A': '1'})
            : null;
      };
      expect(
        await MapLibreNetwork.transformRequest('https://a.org/1', .tile),
        const RequestChange(url: 'https://a.org/1?key=1', headers: {'A': '1'}),
      );
      expect(
        await MapLibreNetwork.transformRequest('https://a.org/s', .style),
        isNull,
      );
    });

    test('keeps a request when the transform throws', () async {
      final errors = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = onError);

      MapLibreNetwork.requestTransform = (url, kind) =>
          throw StateError('no request');
      expect(
        await MapLibreNetwork.transformRequest('https://a.org/s', .style),
        isNull,
      );
      expect(errors.single.exception, isStateError);
    });

    test('notifies on changes only', () {
      var changes = 0;
      void listener() => changes++;
      MapLibreNetwork.changes.addListener(listener);
      addTearDown(() => MapLibreNetwork.changes.removeListener(listener));

      RequestChange? transform(String url, MapResourceKind kind) => null;
      MapLibreNetwork.requestTransform = transform;
      MapLibreNetwork.requestTransform = transform;
      expect(changes, 1);
      MapLibreNetwork.offline = true;
      MapLibreNetwork.offline = true;
      expect(changes, 2);
      final provider = ResourceProvider(
        routes: const [ResourceRoute()],
        callback: (request) => const .passThrough(),
      );
      MapLibreNetwork.resourceProvider = provider;
      MapLibreNetwork.resourceProvider = provider;
      expect(changes, 3);
      MapLibreNetwork.reset();
      expect(changes, 6);
      expect(MapLibreNetwork.offline, isFalse);
      expect(MapLibreNetwork.resourceProvider, isNull);
    });
  });

  group('ResourceProvider', () {
    test('routes compare by value', () {
      final kinds = <MapResourceKind>{}..addAll([.style, .tile]);
      expect(
        const ResourceRoute(urlPrefix: 'app://', kinds: {.tile, .style}),
        ResourceRoute(urlPrefix: 'app://', kinds: kinds),
      );
      expect(
        const ResourceRoute(
          urlPrefix: 'app://',
          kinds: {.tile, .style},
        ).hashCode,
        ResourceRoute(urlPrefix: 'app://', kinds: kinds).hashCode,
      );
      expect(
        const ResourceRoute(urlPrefix: 'app://'),
        isNot(const ResourceRoute(urlPrefix: 'app://', kinds: {.tile})),
      );
    });

    test('responses compare by value', () {
      expect(
        ResourceResponse.bytes(Uint8List.fromList([1, 2])),
        ResourceResponse.bytes(Uint8List.fromList([1, 2])),
      );
      expect(
        ResourceResponse.bytes(Uint8List.fromList([1])),
        isNot(ResourceResponse.bytes(Uint8List.fromList([2]))),
      );
      expect(
        const ResourceResponse.error('a'),
        const ResourceResponse.error('a'),
      );
      expect(
        const ResourceResponse.notFound(),
        isNot(const ResourceResponse.noContent()),
      );
      expect(
        const ResourceResponse.passThrough(),
        const ResourceResponse.passThrough(),
      );
    });

    test('provides resources, also asynchronously', () async {
      final provider = ResourceProvider(
        routes: const [ResourceRoute(urlPrefix: 'app://')],
        callback: (request) async {
          await Future<void>.delayed(Duration.zero);
          return request.kind == .tile
              ? .bytes(Uint8List.fromList([1]))
              : const .notFound();
        },
      );
      expect(
        await MapLibreNetwork.provideResource(
          provider,
          ResourceRequest(url: 'app://1', kind: .tile),
        ),
        ResourceResponse.bytes(Uint8List.fromList([1])),
      );
      expect(
        await MapLibreNetwork.provideResource(
          provider,
          ResourceRequest(url: 'app://s', kind: .style),
        ),
        const ResourceResponse.notFound(),
      );
    });

    test('fails a request when the callback throws', () async {
      final errors = <FlutterErrorDetails>[];
      final onError = FlutterError.onError;
      FlutterError.onError = errors.add;
      addTearDown(() => FlutterError.onError = onError);

      final provider = ResourceProvider(
        routes: const [ResourceRoute()],
        callback: (request) => throw StateError('no ${request.url}'),
      );
      expect(
        await MapLibreNetwork.provideResource(
          provider,
          ResourceRequest(url: 'app://s', kind: .style),
        ),
        isA<ResourceResponseError>(),
      );
      expect(errors.single.exception, isStateError);
    });

    test('a request asks whether it is cancelled', () {
      var cancelled = false;
      final request = ResourceRequest(
        url: 'app://s',
        kind: .style,
        isCancelled: () => cancelled,
      );
      expect(request.isCancelled, isFalse);
      cancelled = true;
      expect(request.isCancelled, isTrue);
      expect(ResourceRequest(url: 'a', kind: .tile).isCancelled, isFalse);
    });

    test('a request asks once for the future of its cancellation', () async {
      var asked = 0;
      final cancel = Completer<void>();
      final request = ResourceRequest(
        url: 'app://s',
        kind: .style,
        whenCancelled: () {
          asked++;
          return cancel.future;
        },
      );
      expect(asked, 0);
      var cancelled = false;
      unawaited(request.cancelled.then((_) => cancelled = true));
      unawaited(request.cancelled);
      expect(asked, 1);
      await Future<void>.delayed(Duration.zero);
      expect(cancelled, isFalse);
      cancel.complete();
      await Future<void>.delayed(Duration.zero);
      expect(cancelled, isTrue);
    });

    test('a range counts both ends', () {
      const range = ResourceRange(start: 0, end: 16383);
      expect(range.length, 16384);
      expect(range, const ResourceRange(start: 0, end: 16383));
      expect(range, isNot(const ResourceRange(start: 1, end: 16383)));
      expect(ResourceRequest(url: 'a', kind: .tile, range: range).range, range);
    });

    test('routes are unmodifiable', () {
      final provider = ResourceProvider(
        callback: (request) => const .passThrough(),
        routes: const [ResourceRoute(urlPrefix: 'app://')],
      );
      expect(
        () => provider.routes.add(const ResourceRoute()),
        throwsUnsupportedError,
      );
    });
  });
}
