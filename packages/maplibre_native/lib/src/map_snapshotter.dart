import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart' show rootBundle;
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Renders [style] at [size], [pixelRatio] and [camera] to a PNG image, on
/// a static map of a runtime of [createRuntime] that renders offscreen on
/// [device], or on a device of its own without one. See
/// `MapSnapshotter.takeSnapshot`.
///
/// The map draws once every resource of the image has loaded
/// (`requestStillImage`), the image is read back to memory
/// (`readTexture`), and the map and runtime are released again, also when
/// the image fails or takes longer than [timeout].
Future<Uint8List> takeMapSnapshot({
  required Future<mln.RuntimeHandle> Function() createRuntime,
  required MapStyle style,
  required ui.Size size,
  required double pixelRatio,
  required ui.Locale textLanguage,
  required Duration timeout,
  CameraUpdate? camera,
  mln.GpuDeviceHandle? device,
}) async {
  final document = await _styleDocument(style);
  // The C API sizes maps in whole logical pixels.
  final width = math.max(1, size.width.round());
  final height = math.max(1, size.height.round());
  final logicalSize = mln.LogicalSize(width: width, height: height);
  final runtime = await createRuntime();
  mln.MapHandle? map;
  var attached = false;
  try {
    map = runtime.createMap(
      mln.MapCreateOptions(
        initialExtent: mln.LogicalExtent(
          width: width,
          height: height,
          scaleFactor: pixelRatio,
        ),
        mapMode: mln.MapMode.static,
        eventMask: mln.RuntimeEventFlag.none,
        textLanguage: textLanguage.toMln(),
        // The map renders one image, so tiles that leave the view are
        // never drawn again.
        tileCacheEnabled: false,
      ),
    );
    await map.ready;
    // Resolved before the style is set, as on a map on screen: without a
    // camera, the map takes the camera of the style.
    if (camera != null) {
      await map.updateCamera(
        mln.CameraUpdate(camera: await camera.toMlnOn(map)),
      );
    }
    await map.attachTarget(
      mln.RenderTarget.offscreen(mln.OffscreenTarget(logicalSize: logicalSize)),
      const mln.RenderAttachOptions(driver: mln.RenderDriverKind.coreWorker),
      device: device,
    );
    attached = true;
    // A style that fails to load fails the image.
    map.setStyle(document).ignore();
    // Releasing the map below cancels a still image that never finishes.
    await map.requestStillImage().timeout(
      timeout,
      onTimeout: () => throw MapSnapshotException(
        'The image did not finish within $timeout.',
      ),
    );
    final image = await map.readTexture();
    return await _encodePng(image);
  } on mln.MaplibreException catch (error, stackTrace) {
    Error.throwWithStackTrace(MapSnapshotException('$error'), stackTrace);
  } finally {
    try {
      if (map != null) {
        if (attached) {
          try {
            await map.detachTarget();
          } on Object {
            // The map and its target are released below either way.
          }
        }
        await map.release();
      }
    } finally {
      await runtime.release();
    }
  }
}

/// The style document of [style]. JSON that fails to parse and an asset
/// that fails to load fail the image, as a style URL that fails to load
/// does.
Future<mln.JsonDocument> _styleDocument(MapStyle style) async {
  try {
    return switch (style) {
      MapStyleJson(:final json) => mln.JsonDocument.text(jsonDecode(json)),
      MapStyleUrl(:final url) => mln.JsonDocument.url(url),
      MapStyleFile(:final path) => mln.JsonDocument.url(
        Uri.file(path).toString(),
      ),
      MapStyleAsset(:final asset) => mln.JsonDocument.text(
        jsonDecode(await rootBundle.loadString(asset)),
      ),
    };
  } on FormatException catch (error, stackTrace) {
    Error.throwWithStackTrace(
      MapSnapshotException('The style is not valid JSON: ${error.message}'),
      stackTrace,
    );
    // `rootBundle` reports a missing asset with a FlutterError.
    // ignore: avoid_catching_errors
  } on FlutterError catch (error, stackTrace) {
    Error.throwWithStackTrace(
      MapSnapshotException('The style failed to load: ${error.message}'),
      stackTrace,
    );
  }
}

/// Encodes the premultiplied RGBA pixels of [image] as a PNG.
Future<Uint8List> _encodePng(mln.TextureReadbackResult image) async {
  final mln.TextureImageInfo(:width, :height, :stride) = image.info;
  final rowBytes = width * 4;
  // Rows without padding, in a buffer of their own: the readback is an
  // unmodifiable view, which the web renderers can't decode.
  final pixels = Uint8List(rowBytes * height);
  for (var row = 0; row < height; row++) {
    pixels.setRange(
      row * rowBytes,
      (row + 1) * rowBytes,
      image.data,
      row * stride,
    );
  }
  final decoded = Completer<ui.Image>();
  ui.decodeImageFromPixels(
    pixels,
    width,
    height,
    ui.PixelFormat.rgba8888,
    decoded.complete,
  );
  final decodedImage = await decoded.future;
  try {
    final png = await decodedImage.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) {
      throw const MapSnapshotException('The image could not be encoded.');
    }
    return Uint8List.sublistView(png);
  } finally {
    decodedImage.dispose();
  }
}
