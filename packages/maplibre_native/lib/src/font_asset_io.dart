import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

/// The `file://` URL of a copy of the Flutter asset [key] of [bundle] in
/// the app's cache directory. The map can't read the app's assets, which
/// sit inside the app's bundle on Android and iOS.
///
/// The copy is written again when its size differs from the asset's, as
/// after an app update.
Future<String> fontAssetUrl(AssetBundle bundle, String key) async {
  final data = await bundle.load(key);
  final directory = await getApplicationCacheDirectory();
  final name = key.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_');
  final file = File('${directory.path}/maplibre_fonts/$name');
  if (!file.existsSync() || file.lengthSync() != data.lengthInBytes) {
    await file.parent.create(recursive: true);
    await file.writeAsBytes(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      flush: true,
    );
  }
  return file.uri.toString();
}
