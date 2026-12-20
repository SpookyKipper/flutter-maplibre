part of 'map_options.dart';

/// A font file for the text that the style's glyphs can't draw, see
/// [MapOptions.fallbackFonts].
///
/// {@category Basic}
@immutable
class FontFace {
  /// Creates a [FontFace] of the font file at [url] for the characters of
  /// [unicodeRange].
  const FontFace({required String this.url, this.unicodeRange = const []})
    : asset = null;

  /// Creates a [FontFace] of the font file that the app bundles as the
  /// Flutter asset [asset] for the characters of [unicodeRange].
  ///
  /// ```dart
  /// FontFace.asset(
  ///   'assets/fonts/NotoSansDevanagari-Regular.ttf',
  ///   unicodeRange: ['U+0900-097F'],
  /// )
  /// ```
  const FontFace.asset(String this.asset, {this.unicodeRange = const []})
    : url = null;

  /// The URL of the font file, such as a TrueType (`.ttf`) or OpenType
  /// (`.otf`) font, with its scheme, such as `https://`. `file://` URLs
  /// load too, except on web. Null for a font of an [asset].
  final String? url;

  /// The key of the Flutter asset of the font file, as in the app's
  /// `pubspec.yaml`. Null for a font of a [url].
  final String? asset;

  /// The characters that the font draws, as CSS `unicode-range` values: a
  /// code point such as `U+0041`, a range such as `U+0900-097F`
  /// (Devanagari), a range with wildcards such as `U+09??`, or a comma list
  /// of them. Defaults to every character the font has. The map reports a
  /// value that is no range as an [ArgumentError] when it is created, and
  /// doesn't show.
  ///
  /// The map takes each character from the first fallback font whose range
  /// covers it, even if that font fails to load.
  final List<String> unicodeRange;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FontFace &&
          url == other.url &&
          asset == other.asset &&
          listEquals(unicodeRange, other.unicodeRange);

  @override
  int get hashCode => Object.hash(url, asset, Object.hashAll(unicodeRange));

  @override
  String toString() => url != null
      ? 'FontFace(url: $url, unicodeRange: $unicodeRange)'
      : 'FontFace.asset($asset, unicodeRange: $unicodeRange)';
}
