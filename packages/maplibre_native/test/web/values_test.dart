@TestOn('browser')
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/web/mln/values.dart';

String _kind(JSObject union) => (union['kind']! as JSString).toDart;

void main() {
  // The kinds are the ones of the TypeScript declarations of
  // `@maplibre/native-ffi`, not the Dart class names, which add `Variant`.
  test('a union variant takes the kind of the TypeScript union', () {
    const curve = PitchLimit.curve(
      PitchLimitCurve(lowZoom: 3, highZoom: 16, highPitch: 60),
    );
    expect(_kind(encodePitchLimit(curve)), 'curve');
    expect(decodePitchLimit(encodePitchLimit(curve)), curve);
    expect(_kind(encodePitchLimit(const PitchLimit.fixed(60))), 'fixed');

    const below = BearingLimit.lockedBelow(
      BearingLimitLockedBelow(minZoom: 5.5),
    );
    expect(_kind(encodeBearingLimit(below)), 'lockedBelow');
    expect(decodeBearingLimit(encodeBearingLimit(below)), below);
  });

  test('a resource provider hands its requests to the Dart callback', () {
    final requests = <ResourceRequestInfo>[];
    final provider = encodeResourceProvider(
      ResourceProvider(
        routes: const [
          ResourceRoute(kinds: ResourceKindFlag.tile, urlPrefix: 'app://'),
        ],
        callback: (request, handle) => requests.add(request),
      ),
    );
    final routes = (provider['routes']! as JSArray<JSObject>).toDart;
    expect((routes.single['urlPrefix']! as JSString).toDart, 'app://');
    (provider['callback']! as JSFunction).callAsFunction(
      null,
      encodeResourceRequestInfo(
        ResourceRequestInfo(
          requestedUrl: 'app://tiles/1/2/3.pbf',
          kind: ResourceKind.tile,
          usage: ResourceUsage.offline,
          range: const ResourceRange(end: 16383),
        ),
      ),
      JSObject(),
    );
    expect(requests.single.requestedUrl, 'app://tiles/1/2/3.pbf');
    expect(requests.single.kind, ResourceKind.tile);
    expect(requests.single.usage, ResourceUsage.offline);
    expect(requests.single.range, const ResourceRange(end: 16383));
  });

  test('a cancel handler calls the Dart callback', () {
    var cancelled = 0;
    final handler = encodeResourceRequestCancelHandler(
      ResourceRequestCancelHandler(callback: () => cancelled++),
    );
    (handler['callback']! as JSFunction).callAsFunction();
    expect(cancelled, 1);
  });
}
