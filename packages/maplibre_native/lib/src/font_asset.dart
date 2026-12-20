/// The URL of a Flutter asset that the map loads as a font file: on web the
/// asset's served URL, elsewhere a copy of it in the app's cache directory.
library;

export 'font_asset_io.dart' if (dart.library.js_interop) 'web/font_asset.dart';
