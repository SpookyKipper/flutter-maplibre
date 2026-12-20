import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/map_renderer.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

import 'offscreen_target.dart';

/// Roboto, which comes with the Flutter SDK for widget tests.
final _roboto = Uri.file(
  '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/'
  'material_fonts/Roboto-Regular.ttf',
).toString();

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

  test('converts fallback fonts', () async {
    expect(await const <FontFace>[].toMln(_RobotoBundle()), isEmpty);
    expect(
      await const [
        FontFace(url: 'https://example.com/a.ttf'),
        FontFace(
          url: 'https://example.com/b.ttf',
          unicodeRange: ['U+0900-097F'],
        ),
      ].toMln(_RobotoBundle()),
      '[{"url":"https://example.com/a.ttf"},'
      '{"url":"https://example.com/b.ttf","unicode-range":["U+0900-097F"]}]',
    );
  });

  /// Whether a map of a style without glyphs places a label, with the
  /// fonts of [fallbackFonts] and without the system's fonts.
  Future<bool> placesLabel(List<FontFace> fallbackFonts) async {
    final idle = Completer<void>();
    final renderer = await MapRenderer.create(
      extent: const mln.LogicalExtent(width: 128, height: 64, scaleFactor: 1),
      localIdeographs: false,
      fallbackFontFaces: await fallbackFonts.toMln(_RobotoBundle()),
      systemFonts: false,
      setUp: (map) => map.setStyle(
        const mln.JsonDocument.text({
          'version': 8,
          'sources': {
            'point': {
              'type': 'geojson',
              'data': {
                'type': 'Point',
                'coordinates': [0, 0],
              },
            },
          },
          'layers': [
            {
              'id': 'label',
              'type': 'symbol',
              'source': 'point',
              'layout': {
                'text-field': 'Hello',
                'text-font': ['Roboto'],
              },
            },
          ],
        }),
      ),
      onEvent: (event) {
        if (event.type == mln.RuntimeEventType.mapIdle && !idle.isCompleted) {
          idle.complete();
        }
      },
      createTarget: (_) => OffscreenTarget(),
    );
    addTearDown(renderer.dispose);
    renderer.start();
    await idle.future.timeout(const Duration(seconds: 20));
    final features = await renderer.queryRenderedFeatures(
      const mln.RenderedQueryGeometry.box(
        mln.ScreenBox(max: mln.ScreenPoint(x: 128, y: 64)),
      ),
    );
    return features.isNotEmpty;
  }

  test('fallback fonts draw labels of a style without glyphs', () async {
    expect(await placesLabel([FontFace(url: _roboto)]), isTrue);
  });

  test('without fallback or system fonts, there is nothing to draw', () async {
    expect(await placesLabel(const []), isFalse);
  });

  test('asset fonts draw labels from a copy in the cache', () async {
    expect(
      await placesLabel(const [FontFace.asset('fonts/Roboto-Regular.ttf')]),
      isTrue,
    );
    expect(
      File('${cache.path}/maplibre_fonts/fonts_Roboto-Regular.ttf')
          .existsSync(),
      isTrue,
    );
  });

  test('a unicode range takes CSS comma lists', () async {
    final json = await [
      const FontFace(
        url: 'https://example.com/a.ttf',
        unicodeRange: ['U+0000-00FF, U+0900-097F', 'U+09??'],
      ),
    ].toMln(_RobotoBundle());
    expect(jsonDecode(json), [
      {
        'url': 'https://example.com/a.ttf',
        'unicode-range': ['U+0000-00FF', 'U+0900-097F', 'U+09??'],
      },
    ]);
  });

  test('a unicode range that is no range throws', () async {
    await expectLater(
      [
        const FontFace(url: 'https://example.com/a.ttf', unicodeRange: ['abc']),
      ].toMln(_RobotoBundle()),
      throwsArgumentError,
    );
  });
}

/// An asset bundle that holds Roboto as `fonts/Roboto-Regular.ttf`.
class _RobotoBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async {
    if (key != 'fonts/Roboto-Regular.ttf') throw StateError('No $key');
    final bytes = File(Uri.parse(_roboto).toFilePath()).readAsBytesSync();
    return ByteData.sublistView(bytes);
  }
}
