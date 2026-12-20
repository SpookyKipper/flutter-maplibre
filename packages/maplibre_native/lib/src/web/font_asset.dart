import 'dart:ui_web' as ui_web;

import 'package:flutter/services.dart';

/// The absolute URL at which the app serves the Flutter asset [key], which
/// the map fetches like any other font file.
Future<String> fontAssetUrl(AssetBundle bundle, String key) async =>
    Uri.base.resolve(ui_web.assetManager.getAssetUrl(key)).toString();
