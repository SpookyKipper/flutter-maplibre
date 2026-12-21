import 'package:flutter/foundation.dart' show defaultTargetPlatform, listEquals;
import 'package:flutter/widgets.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';
import 'package:maplibre_platform_interface/src/cubic.dart';
import 'package:maplibre_platform_interface/src/style/expressions/expression_json.dart';
import 'package:maplibre_platform_interface/src/widget/inherited_model.dart';

part 'camera_feel.dart';
part 'camera_limits.dart';
part 'camera_momentum.dart';
part 'camera_view.dart';
part 'font_face.dart';
part 'map_gestures.dart';
part 'map_movements.dart';
part 'tile_loading.dart';

/// The [MapOptions] class is used to set default values for the [MapLibreMap]
/// widget.
///
/// {@category Basic}
@immutable
class MapOptions {
  /// Creates a new [MapOptions] instance. See fields for more information.
  const MapOptions({
    this.style = MapStyle.demo,
    this.initCamera,
    this.minZoom = 0,
    this.maxZoom = 22,
    this.minPitch = 0,
    this.maxPitch = PitchLimit.standard,
    this.bearingLimit = BearingLimit.standard,
    this.maxBounds,
    this.centerClampedToGround = true,
    this.padding = EdgeInsets.zero,
    this.paddingKeep = PaddingKeep.center,
    this.northOrientation = NorthOrientation.up,
    this.globePanMode = GlobePanMode.turntable,
    this.cameraProjection = const CameraProjection.perspective(),
    this.boundsAnimation,
    this.styleTransitionCurve = const Cubic(0.65, 0, 0.35, 1),
    this.momentum = const CameraMomentum(),
    this.elasticity = const CameraElasticity(),
    this.detents = const CameraDetents(),
    this.notches = const CameraNotches(),
    this.movements = const MapMovements(),
    this.gestures = const MapGestures(),
    this.tiles = const TileLoading(),
    this.maxFrameRate,
    this.loadColor,
    this.terrainSkirts = true,
    this.terrainDrapeMemoryLimit,
    this.localIdeographs = true,
    this.fallbackFonts = const [],
    this.systemFonts = true,
    this.textLanguage,
    this.globalState = const {},
  }) : assert(
         maxFrameRate == null || maxFrameRate > 0,
         'maxFrameRate must be > 0',
       ),
       assert(
         terrainDrapeMemoryLimit == null || terrainDrapeMemoryLimit > 0,
         'terrainDrapeMemoryLimit must be > 0',
       );

  /// Find the [MapOptions] of the closest [MapLibreMap] in the widget tree.
  /// Returns null if called outside of the [MapLibreMap.children].
  static MapOptions? maybeOf(BuildContext context) =>
      MapLibreInheritedModel.maybeMapControllerOf(context)?.options;

  /// Find the [MapOptions] of the closest [MapLibreMap] in the widget tree.
  /// Throws an [StateError] if called outside of the [MapLibreMap.children].
  static MapOptions of(BuildContext context) =>
      maybeOf(context) ??
      (throw StateError('Unable to find an instance of MapOptions'));

  /// The style of the map. Defaults to the MapLibre demo style
  /// ([MapStyle.demo]).
  ///
  /// The map loads a new style when this changes, which removes the layers
  /// added with [StyleLayers.add]. [MapLibreMap.onStyleLoaded] reports each
  /// loaded style.
  final MapStyle style;

  /// The camera that the map starts with, at a position
  /// ([CameraUpdate.position]) or fitted to a target, such as bounds
  /// ([CameraUpdate.bounds]).
  ///
  /// If null, the map starts at the camera of its style (the style's
  /// `center`, `zoom`, `bearing` and `pitch`). Changes after the map was
  /// created have no effect; move the camera with [MapController] instead.
  final CameraUpdate? initCamera;

  /// The minimum zoom level. Allowed values are 0-24. Defaults to 0.
  final double minZoom;

  /// The maximum zoom level. Allowed values are 0-24. Defaults to 22.
  final double maxZoom;

  /// The minimum camera pitch / tilt in degrees. Allowed values are 0-180.
  /// Defaults to 0.
  final double minPitch;

  /// The maximum camera pitch / tilt, the same at every zoom level
  /// ([PitchLimit.fixed]) or rising with the zoom ([PitchLimit.curve]).
  /// Allowed values are 0-180 degrees. Where the ceiling is below
  /// [minPitch], such as at low zoom levels with a curve, [minPitch] wins.
  ///
  /// Defaults to [PitchLimit.standard], which keeps the whole world flat and
  /// lets the camera tilt up to 60 degrees from zoom 16:
  ///
  /// ```dart
  /// MapOptions(maxPitch: .fixed(85))
  /// ```
  final PitchLimit maxPitch;

  /// How the bearing of the camera may change. Defaults to
  /// [BearingLimit.standard], north up below zoom 5.5 and free from there.
  /// [BearingLimit.free] lets the map turn at every zoom level.
  final BearingLimit bearingLimit;

  /// The area that the whole view stays in. No constraints are in place if
  /// set to `null`.
  final GeoBox? maxBounds;

  /// Whether the center of the camera stands on the 3D terrain. Defaults to
  /// true: over a terrain, the map replaces the [CameraPosition.centerAltitude]
  /// of every camera with the height of the ground.
  ///
  /// Set it to false to look at a point above or below the ground, with
  /// [CameraUpdatePosition.centerAltitude] or [CameraUpdate.lookAt].
  /// Without a terrain, it has no effect.
  final bool centerClampedToGround;

  /// The insets in logical pixels of the area that the user can see, for
  /// example clear of a bottom sheet, a keyboard or the system's safe areas.
  /// The camera's [CameraPosition.center] draws at its
  /// [CameraPosition.focus] inside this area, and camera fits fit into it.
  /// [maxBounds] still holds the whole map, the part behind the padding
  /// included.
  ///
  /// A change applies at once, like a new size of the map: the center stays
  /// and moves with the area. Negative insets count as 0. Defaults to
  /// [EdgeInsets.zero].
  final EdgeInsets padding;

  /// What stays in place when [padding] changes: the center of the camera,
  /// which moves with the visible area, or the picture under the new
  /// [CameraPosition.focus]. Defaults to [PaddingKeep.center].
  final PaddingKeep paddingKeep;

  /// Where north points on the screen at a bearing of 0, for example to
  /// the right on a display that is mounted on its side. The whole map
  /// turns, the bearing and the gestures included, so a bearing of 0 keeps
  /// north at this side. Defaults to [NorthOrientation.up].
  final NorthOrientation northOrientation;

  /// How pan, fling and anchored zoom gestures turn a globe. Defaults to
  /// [GlobePanMode.turntable], which keeps the bearing.
  final GlobePanMode globePanMode;

  /// How the camera draws heights: in perspective, or as a fixed shift on
  /// the screen ([CameraProjection.oblique]). Defaults to
  /// [CameraProjection.perspective].
  final CameraProjection cameraProjection;

  /// How the camera moves back inside [maxBounds], the zoom range
  /// ([minZoom], [maxZoom]) or the pitch limits ([minPitch], [maxPitch]) when
  /// they get tighter, for example when a new [maxBounds] leaves out the
  /// camera's center. Null, the default, moves it at once.
  ///
  /// ```dart
  /// MapOptions(
  ///   maxBounds: city,
  ///   boundsAnimation: CameraAnimationEase(
  ///     duration: Duration(milliseconds: 500),
  ///   ),
  /// )
  /// ```
  final CameraAnimationEase? boundsAnimation;

  /// The progress over time of the style's transitions, such as a layer
  /// fading to a new color or opacity. The style's `transition` and the
  /// [StyleTransition] of each property set their duration and delay.
  ///
  /// Defaults to `Cubic(0.65, 0, 0.35, 1)`, which eases in and out.
  final Cubic styleTransitionCurve;

  /// How the camera glides on after a drag, pinch or turn is released, per
  /// axis. Defaults to the glide of mln-rs on every axis;
  /// [CameraMomentum.none] stops the camera with the release.
  final CameraMomentum momentum;

  /// How far gestures may stretch the camera past its limits before it
  /// springs back, per axis. Defaults to the stretch of mln-rs;
  /// [CameraElasticity.none] stops gestures hard at the limits.
  final CameraElasticity elasticity;

  /// Values that gestures slow down at and snap to, per axis. Defaults to
  /// north on the bearing; [CameraDetents.none] turns them off.
  final CameraDetents detents;

  /// Values that report [MapLibreMap.onCameraNotch] when a gesture moves
  /// the camera across them. Defaults to north on the bearing.
  final CameraNotches notches;

  /// How the user may move the camera, whatever the gesture.
  final MapMovements movements;

  /// The gestures that move the camera.
  final MapGestures gestures;

  /// Which tiles the map loads and keeps in memory. Defaults to the
  /// settings of the map engine.
  final TileLoading tiles;

  /// The most frames per second that the map renders, for example 30 to
  /// save battery and heat in an app that shows a map all day.
  ///
  /// The map renders about as many frames as the display shows, and only
  /// while something changes. Null renders at the refresh rate of the
  /// display. [MapLibreMap.paused] stops rendering entirely.
  final int? maxFrameRate;

  /// The color that the map shows until it has drawn its first frame, such
  /// as a dark color in a dark app, to avoid a white flash while the style
  /// loads. Null shows nothing, so the widgets behind the map show through.
  final Color? loadColor;

  /// Whether 3D terrain draws skirts, which hide the cracks between its
  /// tiles. Turn them off when translucent layers over the terrain show them.
  /// Defaults to true.
  ///
  /// Read once, when the map is created.
  final bool terrainSkirts;

  /// The most GPU memory, in bytes, for the layers drawn over the 3D
  /// terrain. Past it, the terrain farthest from the center of the view
  /// looks blurrier. Null sets no limit.
  ///
  /// Read once, when the map is created.
  final int? terrainDrapeMemoryLimit;

  /// Whether local fonts draw CJK ideographs, kana and Hangul instead of
  /// the style's glyphs: the [fallbackFonts], then the device's fonts if
  /// [systemFonts] is on. The map then downloads only the glyph ranges of
  /// other scripts, and shows CJK labels without waiting for them. The
  /// system's font matcher picks the device's font for each character and
  /// the user's preferred languages.
  ///
  /// Defaults to true. False draws the style's glyphs.
  ///
  /// Read once, when the map is created.
  final bool localIdeographs;

  /// Font files for the text that the style's glyphs can't draw, before the
  /// device's fonts. Each character comes from the first font whose
  /// [FontFace.unicodeRange] covers it; if that font fails to load, such as
  /// on a missing file or without network, the fonts after it don't draw the
  /// character either.
  ///
  /// The style's glyphs can't shape complex scripts such as Devanagari,
  /// Myanmar or Khmer, so their labels come out broken. The map shapes such
  /// text with these fonts, and also draws the characters that the style's
  /// glyphs lack and, with [localIdeographs], CJK with them.
  ///
  /// ```dart
  /// MapOptions(
  ///   fallbackFonts: [
  ///     FontFace.asset(
  ///       'assets/fonts/NotoSansDevanagari-Regular.ttf',
  ///       unicodeRange: ['U+0900-097F'],
  ///     ),
  ///     FontFace(url: 'https://example.com/NotoSansMyanmar-Regular.ttf'),
  ///   ],
  /// )
  /// ```
  ///
  /// Defaults to none. Read once, when the map is created.
  final List<FontFace> fallbackFonts;

  /// Whether the map draws with the device's fonts what the style's glyphs
  /// and the [fallbackFonts] don't, such as complex scripts and, with
  /// [localIdeographs], CJK. On web, the browser draws these characters.
  ///
  /// Turn it off for the same labels on every device, for example in
  /// screenshot tests: the map then draws only the style's glyphs and the
  /// [fallbackFonts].
  ///
  /// Defaults to true. Read once, when the map is created.
  final bool systemFonts;

  /// The language of the map's labels, for fonts that draw some letters in
  /// forms of their own for a language, such as Serbian Cyrillic or
  /// Traditional Chinese. It applies to the text that the map draws with the
  /// style's font files and the device's fonts, not to glyphs that the style
  /// downloads, and doesn't pick which name of a feature a label shows.
  ///
  /// Defaults to the app's locale ([Localizations.localeOf], or the
  /// platform's locale without [Localizations]).
  ///
  /// Read once, when the map is created.
  final Locale? textLanguage;

  /// Values of the style's global state by name, which layers read with
  /// [Expression.globalState]. They override the defaults of the style's
  /// `state`, also in every style that loads later.
  ///
  /// The map sets the values that changed when this changes. A name that is
  /// removed, or whose value is null, goes back to the style's default.
  /// [StyleController.globalState] reads the result.
  ///
  /// The values must be JSON values: bool, num, String, and lists and maps
  /// of them.
  ///
  /// ```dart
  /// MapOptions(globalState: {'units': imperial ? 'imperial' : 'metric'})
  /// ```
  ///
  /// Defaults to no values.
  final Map<String, Object?> globalState;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MapOptions &&
          style == other.style &&
          initCamera == other.initCamera &&
          minZoom == other.minZoom &&
          maxZoom == other.maxZoom &&
          minPitch == other.minPitch &&
          maxPitch == other.maxPitch &&
          bearingLimit == other.bearingLimit &&
          maxBounds == other.maxBounds &&
          centerClampedToGround == other.centerClampedToGround &&
          padding == other.padding &&
          paddingKeep == other.paddingKeep &&
          northOrientation == other.northOrientation &&
          globePanMode == other.globePanMode &&
          cameraProjection == other.cameraProjection &&
          boundsAnimation == other.boundsAnimation &&
          styleTransitionCurve.equals(other.styleTransitionCurve) &&
          momentum == other.momentum &&
          elasticity == other.elasticity &&
          detents == other.detents &&
          notches == other.notches &&
          movements == other.movements &&
          gestures == other.gestures &&
          tiles == other.tiles &&
          maxFrameRate == other.maxFrameRate &&
          loadColor == other.loadColor &&
          terrainSkirts == other.terrainSkirts &&
          terrainDrapeMemoryLimit == other.terrainDrapeMemoryLimit &&
          localIdeographs == other.localIdeographs &&
          listEquals(fallbackFonts, other.fallbackFonts) &&
          systemFonts == other.systemFonts &&
          textLanguage == other.textLanguage &&
          jsonEquals(globalState, other.globalState);

  @override
  int get hashCode => Object.hashAll([
    style,
    initCamera,
    minZoom,
    maxZoom,
    minPitch,
    maxPitch,
    bearingLimit,
    maxBounds,
    centerClampedToGround,
    padding,
    paddingKeep,
    northOrientation,
    globePanMode,
    cameraProjection,
    boundsAnimation,
    styleTransitionCurve.valueHash,
    momentum,
    elasticity,
    detents,
    notches,
    movements,
    gestures,
    tiles,
    maxFrameRate,
    loadColor,
    terrainSkirts,
    terrainDrapeMemoryLimit,
    localIdeographs,
    Object.hashAll(fallbackFonts),
    systemFonts,
    textLanguage,
    jsonHash(globalState),
  ]);
}
