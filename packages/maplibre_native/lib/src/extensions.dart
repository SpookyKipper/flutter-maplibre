/// Conversions between the types of this plugin and those of
/// `maplibre_native_ffi`: `toMln()` converts to the C API, `to<Type>()`
/// converts back. Not exported publicly.
library;

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart' show AssetBundle;
import 'package:flutter/widgets.dart' show Alignment, Cubic, EdgeInsets;
import 'package:geobase/geobase.dart' show GeometryBuilder, WGS84;
import 'package:maplibre_native/src/font_asset.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// The map events that the state always handles. Others, such as the render
/// events of every frame, are only queued while [MapLibreMap] has a callback
/// for them, see [MapLibreMapExt.eventMask].
final mln.RuntimeEventFlag _baseEventMask =
    mln.RuntimeEventFlag.mapCameraWillChange |
    mln.RuntimeEventFlag.mapCameraIsChanging |
    mln.RuntimeEventFlag.mapCameraDidChange |
    mln.RuntimeEventFlag.mapCameraMotionChanged |
    mln.RuntimeEventFlag.mapStyleLoaded |
    mln.RuntimeEventFlag.mapIdle |
    mln.RuntimeEventFlag.mapSourceChanged |
    mln.RuntimeEventFlag.mapLoadingFailed |
    mln.RuntimeEventFlag.mapRenderError |
    mln.RuntimeEventFlag.mapGlyphsError |
    mln.RuntimeEventFlag.mapSpriteError;

/// Extension methods for [Locale].
extension LocaleExt on Locale {
  /// The BCP 47 tag of this locale for the `textLanguage` of a map, or an
  /// empty string for `und`, which keeps the style's own label forms.
  String toMln() => languageCode == 'und' ? '' : toLanguageTag();
}

/// Extension methods for lists of [FontFace]s.
extension FontFaceListExt on List<FontFace> {
  /// These font faces as the JSON of `MapCreateOptions.fallbackFontFaces`,
  /// in the format of a font face of a style's `font-faces`, or empty for
  /// none. The URLs of asset fonts come from [bundle].
  ///
  /// Throws an [ArgumentError] for a `unicodeRange` value that is no range,
  /// which would fail the map's creation with a less specific error. A
  /// comma list is split into its ranges, as the C API takes one per entry.
  Future<String> toMln(AssetBundle bundle) async {
    if (isEmpty) return '';
    return jsonEncode([
      for (final face in this)
        {
          'url': switch (face) {
            FontFace(:final String url) => url,
            FontFace(:final String asset) => await fontAssetUrl(bundle, asset),
            _ => throw StateError('$face has neither a URL nor an asset'),
          },
          if (face.unicodeRange.isNotEmpty)
            'unicode-range': [
              for (final value in face.unicodeRange)
                for (final range in value.split(','))
                  _unicodeRange(range.trim(), face),
            ],
        },
    ]);
  }

  static final _unicodeRangePattern = RegExp(
    r'^U\+(?:[0-9A-F]{1,6}(?:-[0-9A-F]{1,6})?|[0-9A-F]{0,5}\?{1,6})$',
    caseSensitive: false,
  );

  static String _unicodeRange(String range, FontFace face) {
    if (!_unicodeRangePattern.hasMatch(range)) {
      throw ArgumentError.value(
        range,
        'unicodeRange',
        'not a unicode-range such as U+0900-097F in $face',
      );
    }
    return range;
  }
}

/// Extension methods for [mln.LogSeverity].
extension MlnLogSeverityExt on mln.LogSeverity {
  /// The [MapLogSeverity] of this severity.
  MapLogSeverity toMapLogSeverity() => switch (this) {
    mln.LogSeverity.warning => .warning,
    mln.LogSeverity.error => .error,
    _ => .info,
  };
}

/// Extension methods for [mln.LogEvent].
extension MlnLogEventExt on mln.LogEvent {
  /// The [MapLogCategory] of this event, [MapLogCategory.general] for an
  /// event that this plugin doesn't know.
  MapLogCategory toMapLogCategory() => switch (this) {
    mln.LogEvent.setup => .setup,
    mln.LogEvent.parseStyle => .parseStyle,
    mln.LogEvent.parseTile => .parseTile,
    mln.LogEvent.render => .render,
    mln.LogEvent.style => .style,
    mln.LogEvent.database => .database,
    mln.LogEvent.httpRequest => .httpRequest,
    mln.LogEvent.sprite => .sprite,
    mln.LogEvent.image => .image,
    mln.LogEvent.graphicsBackend => .graphicsBackend,
    mln.LogEvent.crash => .crash,
    mln.LogEvent.glyph => .glyph,
    mln.LogEvent.timing => .timing,
    _ => .general,
  };
}

/// Extension methods for the [MapLibreMap] widget.
extension MapLibreMapExt on MapLibreMap {
  /// The events that the callbacks of this map need.
  mln.RuntimeEventFlag get eventMask =>
      _baseEventMask |
      (onLoadingStarted != null
          ? mln.RuntimeEventFlag.mapLoadingStarted
          : mln.RuntimeEventFlag.none) |
      (onLoadingFinished != null
          ? mln.RuntimeEventFlag.mapLoadingFinished
          : mln.RuntimeEventFlag.none) |
      (onStyleImageMissing != null || resolveStyleImage != null
          ? mln.RuntimeEventFlag.mapStyleImageMissing
          : mln.RuntimeEventFlag.none) |
      (onTile != null
          ? mln.RuntimeEventFlag.mapTileAction
          : mln.RuntimeEventFlag.none) |
      (onCameraNotch != null
          ? mln.RuntimeEventFlag.mapCameraNotch
          : mln.RuntimeEventFlag.none) |
      (onRenderFrame != null
          ? mln.RuntimeEventFlag.mapRenderFrameFinished
          : mln.RuntimeEventFlag.none) |
      (onRenderMap != null
          ? mln.RuntimeEventFlag.mapRenderMapFinished
          : mln.RuntimeEventFlag.none) |
      (onGlyphs != null
          ? mln.RuntimeEventFlag.mapGlyphsRequested |
                mln.RuntimeEventFlag.mapGlyphsLoaded
          : mln.RuntimeEventFlag.none) |
      (onSprite != null
          ? mln.RuntimeEventFlag.mapSpriteRequested |
                mln.RuntimeEventFlag.mapSpriteLoaded
          : mln.RuntimeEventFlag.none);
}

/// Extension methods for the [StyleImageOptions] class.
extension StyleImageOptionsExt on StyleImageOptions {
  /// These options for an image of [pixelRatio].
  mln.StyleImageOptions toMln(double pixelRatio) => mln.StyleImageOptions(
    pixelRatio: pixelRatio,
    sdf: sdf,
    stretchX: [
      for (final (from, to) in stretchX) mln.ImageStretch(from: from, to: to),
    ],
    stretchY: [
      for (final (from, to) in stretchY) mln.ImageStretch(from: from, to: to),
    ],
    content: switch (content) {
      null => null,
      final content => mln.ImageContent(
        left: content.left,
        top: content.top,
        right: content.right,
        bottom: content.bottom,
      ),
    },
    textFitWidth: textFitWidth?.toMln(),
    textFitHeight: textFitHeight?.toMln(),
    keepUnused: keepUnused,
  );
}

/// Extension methods for the [mln.StyleImageInfo] class.
extension MlnStyleImageInfoExt on mln.StyleImageInfo {
  /// This image, with its premultiplied pixels converted to straight alpha.
  StyleImage toStyleImage() {
    final straight = Uint8List(width * height * 4);
    for (var i = 0; i < straight.length; i += 4) {
      final alpha = pixels[i + 3];
      straight[i + 3] = alpha;
      if (alpha == 0) continue;
      for (var c = i; c < i + 3; c++) {
        straight[c] = math.min(255, (pixels[c] * 255 + alpha ~/ 2) ~/ alpha);
      }
    }
    return StyleImage(
      width: width,
      height: height,
      pixels: straight,
      pixelRatio: pixelRatio,
      options: StyleImageOptions(
        sdf: sdf,
        stretchX: [for (final stretch in stretchX) (stretch.from, stretch.to)],
        stretchY: [for (final stretch in stretchY) (stretch.from, stretch.to)],
        content: switch (content) {
          null => null,
          final content => Rect.fromLTRB(
            content.left,
            content.top,
            content.right,
            content.bottom,
          ),
        },
        textFitWidth: textFitWidth?.toImageTextFit(),
        textFitHeight: textFitHeight?.toImageTextFit(),
        keepUnused: keepUnused,
      ),
    );
  }
}

/// Extension methods for the [mln.StyleImageTextFit] enum.
extension MlnStyleImageTextFitExt on mln.StyleImageTextFit {
  /// This fit, or null if this plugin doesn't know it.
  ImageTextFit? toImageTextFit() => switch (this) {
    mln.StyleImageTextFit.stretchOrShrink => .stretchOrShrink,
    mln.StyleImageTextFit.stretchOnly => .stretchOnly,
    mln.StyleImageTextFit.proportional => .proportional,
    _ => null,
  };
}

/// Extension methods for the [ImageTextFit] enum.
extension ImageTextFitExt on ImageTextFit {
  /// This fit in MapLibre Native.
  mln.StyleImageTextFit toMln() => switch (this) {
    .stretchOrShrink => mln.StyleImageTextFit.stretchOrShrink,
    .stretchOnly => mln.StyleImageTextFit.stretchOnly,
    .proportional => mln.StyleImageTextFit.proportional,
  };
}

/// Converts a [FeatureRef] for the C API.
extension FeatureRefExt on FeatureRef {
  /// The selector of the feature state of this feature.
  mln.FeatureStateSelector toMln() => mln.FeatureStateSelector(
    sourceId: sourceId,
    sourceLayerId: sourceLayer ?? '',
    featureId: switch (id) {
      final int id when id >= 0 => mln.FeatureIdUintValue(id),
      final int id => mln.FeatureIdIntValue(id),
      final double id => mln.FeatureIdDoubleValue(id),
      final id => mln.FeatureIdStringValue(id.toString()),
    },
  );
}

/// Extension methods for the [Geographic] class.
extension GeographicExt on Geographic {
  /// This position in the C API.
  mln.LatLng toMln() => mln.LatLng(latitude: lat, longitude: lon);
}

/// Extension methods for the [GeoBox] class.
extension GeoBoxExt on GeoBox {
  /// These bounds in the C API. Bounds across the antimeridian
  /// ([GeoBox.spansAntimeridian]) get an east beyond 180, as the C API
  /// takes no east less than the west.
  mln.LatLngBounds toMln() => mln.LatLngBounds(
    southwest: mln.LatLng(latitude: south, longitude: west),
    northeast: mln.LatLng(
      latitude: north,
      longitude: spansAntimeridian ? east + 360 : east,
    ),
  );
}

/// Extension methods for [PitchLimit].
extension PitchLimitExt on PitchLimit {
  /// This pitch ceiling in the C API.
  mln.PitchLimit toMln() => switch (this) {
    PitchLimitFixed(:final pitch) => mln.PitchLimit.fixed(pitch),
    final PitchLimitCurve curve => mln.PitchLimit.curve(
      mln.PitchLimitCurve(
        lowZoom: curve.lowZoom,
        highZoom: curve.highZoom,
        lowPitch: curve.lowPitch,
        highPitch: curve.highPitch,
        curve: mln.UnitBezier(
          x1: curve.easing.a,
          y1: curve.easing.b,
          x2: curve.easing.c,
          y2: curve.easing.d,
        ),
      ),
    ),
  };
}

/// Extension methods for [BearingLimit].
extension BearingLimitExt on BearingLimit {
  /// This bearing constraint in the C API.
  mln.BearingLimit toMln() => switch (this) {
    BearingLimitFree() => const mln.BearingLimit.free(),
    BearingLimitLocked(:final bearing) => mln.BearingLimit.locked(bearing),
    BearingLimitLockedBelow(:final zoom, :final bearing) =>
      mln.BearingLimit.lockedBelow(
        mln.BearingLimitLockedBelow(minZoom: zoom, bearing: bearing),
      ),
  };
}

/// Extension methods for the [CameraElasticity] class.
extension CameraElasticityExt on CameraElasticity {
  /// This stretch in the C API; a zeroed axis stops hard.
  mln.CameraElasticity toMln() => mln.CameraElasticity(
    zoom: zoom.toMln(),
    pitch: pitch.toMln(),
    bearing: bearing.toMln(),
    pan: pan.toMln(),
  );
}

/// Extension methods for an optional [AxisElasticity].
extension AxisElasticityExt on AxisElasticity? {
  /// This stretch of one axis in the C API, zeroed for none.
  mln.AxisElasticity toMln() => switch (this) {
    null => const mln.AxisElasticity(),
    final elasticity => mln.AxisElasticity(
      maxOverscroll: elasticity.maxOverscroll,
      resistance: elasticity.resistance,
      responseMs: elasticity.response.inMilliseconds,
      dampingRatio: elasticity.dampingRatio,
    ),
  };
}

/// Extension methods for the [CameraDetents] class.
extension CameraDetentsExt on CameraDetents {
  /// These stops in the C API; a zeroed axis has none.
  mln.CameraDetents toMln() => mln.CameraDetents(
    zoom: zoom.toMln(),
    bearing: bearing.toMln(),
    pitch: pitch.toMln(),
  );
}

/// Extension methods for an optional [AxisDetent].
extension AxisDetentExt on AxisDetent? {
  /// These stops of one axis in the C API, zeroed for none.
  mln.AxisDetent toMln() => switch (this) {
    null => const mln.AxisDetent(),
    final detent => mln.AxisDetent(
      spacing: detent.spacing,
      offset: detent.offset,
      width: detent.width,
      strength: detent.strength,
      snapTolerance: detent.snapTolerance,
      snapDurationMs: detent.snapDuration.inMicroseconds / 1000,
    ),
  };
}

/// Extension methods for the [CameraNotches] class.
extension CameraNotchesExt on CameraNotches {
  /// These notches in the C API.
  mln.CameraNotches toMln() {
    mln.AxisNotches axis(List<AxisNotch> notches) => mln.AxisNotches(
      notches: [
        for (final notch in notches)
          mln.AxisNotch(
            spacing: notch.spacing,
            offset: notch.offset,
            kind: notch.kind,
          ),
      ],
    );
    return mln.CameraNotches(
      zoom: axis(zoom),
      bearing: axis(bearing),
      pitch: axis(pitch),
    );
  }
}

/// Extension methods for [mln.RuntimeEventCameraNotch].
extension MlnRuntimeEventCameraNotchExt on mln.RuntimeEventCameraNotch {
  /// This notch as a [MapEventCameraNotch], or null for an axis that this
  /// plugin doesn't know.
  MapEventCameraNotch? toMapEvent() {
    final axis = switch (this.axis) {
      mln.CameraAxis.zoom => CameraAxis.zoom,
      mln.CameraAxis.bearing => CameraAxis.bearing,
      mln.CameraAxis.pitch => CameraAxis.pitch,
      _ => null,
    };
    if (axis == null) return null;
    return MapEventCameraNotch(
      axis: axis,
      value: value,
      kind: kind,
      momentum: source == mln.CameraNotchSource.momentum,
    );
  }
}

/// Extension methods for the [CameraMomentum] class.
extension CameraMomentumExt on CameraMomentum {
  /// This momentum in the C API.
  mln.CameraMomentum toMln() => mln.CameraMomentum(
    pan: pan.toMln(),
    zoom: zoom.toMln(),
    bearing: bearing.toMln(),
    pitch: pitch.toMln(),
  );
}

/// Extension methods for the [AxisMomentum] class.
extension AxisMomentumExt on AxisMomentum {
  /// This glide of one axis in the C API.
  mln.AxisMomentum toMln() => switch (this) {
    AxisMomentumNone() => const mln.AxisMomentum(
      data: mln.AxisMomentumDataNone(),
    ),
    final AxisMomentumFriction friction => mln.AxisMomentum(
      minSpeed: friction.minSpeed,
      maxSpeed: friction.maxSpeed,
      maxDistance: friction.maxDistance,
      data: mln.AxisMomentumDataFriction(
        mln.MomentumFriction(
          halfLifeMs: friction.halfLife.inMicroseconds / 1000,
          stopSpeed: friction.stopSpeed,
        ),
      ),
    ),
    final AxisMomentumCurve curve => mln.AxisMomentum(
      minSpeed: curve.minSpeed,
      maxSpeed: curve.maxSpeed,
      maxDistance: curve.maxDistance,
      data: mln.AxisMomentumDataCurve(
        mln.MomentumCurve(
          referenceSpeed: curve.referenceSpeed,
          durationMs: curve.duration.inMicroseconds / 1000,
          durationExponent: curve.durationExponent,
          easing: mln.UnitBezier(
            x1: curve.easing.a,
            y1: curve.easing.b,
            x2: curve.easing.c,
            y2: curve.easing.d,
          ),
        ),
      ),
    ),
  };
}

/// Extension methods for the [ExpressionType] enum.
extension ExpressionTypeExt on ExpressionType {
  /// This result type of an expression in the C API.
  mln.StyleExpressionTypeKind toMln() => switch (this) {
    ExpressionType.number => mln.StyleExpressionTypeKind.number,
    ExpressionType.string => mln.StyleExpressionTypeKind.string,
    ExpressionType.boolean => mln.StyleExpressionTypeKind.boolean,
    ExpressionType.color => mln.StyleExpressionTypeKind.color,
    ExpressionType.array => mln.StyleExpressionTypeKind.array,
  };
}

/// Extension methods for the [GlobePanMode] enum.
extension GlobePanModeExt on GlobePanMode {
  /// This globe pan mode in the C API.
  mln.GlobePanMode toMln() => switch (this) {
    GlobePanMode.turntable => mln.GlobePanMode.turntable,
    GlobePanMode.trackball => mln.GlobePanMode.trackball,
  };
}

/// Extension methods for the [NorthOrientation] enum.
extension NorthOrientationExt on NorthOrientation {
  /// This north orientation in the C API.
  mln.NorthOrientation toMln() => switch (this) {
    NorthOrientation.up => mln.NorthOrientation.up,
    NorthOrientation.right => mln.NorthOrientation.right,
    NorthOrientation.down => mln.NorthOrientation.down,
    NorthOrientation.left => mln.NorthOrientation.left,
  };
}

/// Extension methods for the [PaddingKeep] enum.
extension PaddingKeepExt on PaddingKeep {
  /// What a padding change keeps, in the C API.
  mln.PaddingKeep toMln() => switch (this) {
    PaddingKeep.center => mln.PaddingKeep.center,
    PaddingKeep.picture => mln.PaddingKeep.picture,
  };
}

/// Extension methods for the [CameraProjection] class.
extension CameraProjectionExt on CameraProjection {
  /// This camera projection in the C API.
  mln.CameraProjection toMln() => switch (this) {
    CameraProjectionPerspective() => const mln.CameraProjection.perspective(),
    CameraProjectionOblique(:final heightOffset) =>
      mln.CameraProjection.oblique(
        mln.ObliqueProjection(heightOffset: heightOffset.toMln()),
      ),
  };
}

/// Extension methods for the [Offset] class.
extension OffsetExt on Offset {
  /// This screen location in the C API.
  mln.ScreenPoint toMln() => mln.ScreenPoint(x: dx, y: dy);
}

/// Extension methods for the [Rect] class.
extension RectExt on Rect {
  /// This rectangle on screen in the C API.
  mln.ScreenBox toMln() =>
      mln.ScreenBox(min: topLeft.toMln(), max: bottomRight.toMln());
}

/// Extension methods for the [EdgeInsets] class.
extension EdgeInsetsExt on EdgeInsets {
  /// This padding in the C API, which rejects negative insets, so they
  /// become 0.
  mln.EdgeInsets toMln() => mln.EdgeInsets(
    top: math.max(0, top),
    left: math.max(0, left),
    bottom: math.max(0, bottom),
    right: math.max(0, right),
  );
}

/// Extension methods for the [Alignment] class.
extension AlignmentExt on Alignment {
  /// This alignment as the camera focus of the C API, fractions of the
  /// visible area from its top left corner. The C API rejects a focus
  /// outside the area, so the alignment is clamped to -1..1.
  mln.Focus toMln() => mln.Focus(
    x: (x.clamp(-1.0, 1.0) + 1) / 2,
    y: (y.clamp(-1.0, 1.0) + 1) / 2,
  );
}

/// Extension methods for the [mln.Focus] class.
extension MlnFocusExt on mln.Focus {
  /// This camera focus as an [Alignment].
  Alignment toAlignment() => Alignment(x * 2 - 1, y * 2 - 1);
}

/// The native camera of a [CameraUpdate].
extension CameraUpdateExt on CameraUpdate {
  /// The native camera that this update moves [map] to. Fits are resolved
  /// at the map's size.
  Future<mln.CameraOptions> toMlnOn(mln.MapHandle map) async {
    final update = this;
    switch (update) {
      case CameraUpdatePosition():
        return update.toMln();
      case CameraUpdateLookAt():
        final view = map.getSnapshot().view;
        return update.toMln(
          height: view.extent.height.toDouble(),
          fieldOfView: view.camera.fieldOfView,
        );
      case CameraUpdateFit():
        return map.cameraForArea(
          switch (update) {
            CameraUpdateBounds(:final bounds) => mln.CameraFitArea.bounds(
              bounds.toMln(),
            ),
            CameraUpdatePoints(:final points) =>
              points.isEmpty
                  ? throw ArgumentError.value(
                      points,
                      'points',
                      'must not be empty',
                    )
                  : mln.CameraFitArea.coordinates(
                      mln.CameraFitCoordinates(
                        coordinates: [
                          for (final point in points) point.toMln(),
                        ],
                      ),
                    ),
            CameraUpdateGeometry(:final geometry) =>
              mln.CameraFitArea.geometryJson(jsonDecode(geometry.toText())),
          },
          fitOptions: mln.CameraFitOptions(
            margin: update.margin.toMln(),
            focus: update.focus?.toMln(),
            center: update.center?.toMln(),
            bearing: update.bearing,
            pitch: update.pitch,
            maxZoom: update.maxZoom,
          ),
        );
    }
  }
}

/// Extension methods for the [CameraUpdatePosition] class.
extension CameraUpdatePositionExt on CameraUpdatePosition {
  /// This update as the camera options of the C API. Values that are null
  /// stay as they are.
  mln.CameraOptions toMln() => mln.CameraOptions(
    center: center?.toMln(),
    zoom: zoom,
    bearing: bearing,
    pitch: pitch,
    roll: roll,
    focus: focus?.toMln(),
    anchor: anchor?.toMln(),
    fieldOfView: fieldOfView,
    centerAltitude: centerAltitude,
  );
}

/// Extension methods for the [CameraUpdateLookAt] class.
extension CameraUpdateLookAtExt on CameraUpdateLookAt {
  /// This update as the camera options of the C API, for a map
  /// [height] logical pixels high with a vertical [fieldOfView] in degrees.
  ///
  /// The camera centers on [CameraUpdateLookAt.target] and sits at a
  /// distance from it that the zoom level gives (half the [height] over the
  /// tangent of half the [fieldOfView], in pixels of a world 512 pixels wide
  /// at zoom 0), so the zoom, bearing and pitch come from the Web Mercator
  /// offset between both positions. The bearing stays as it is when
  /// [CameraUpdateLookAt.from] is right above or below the target.
  mln.CameraOptions toMln({
    required double height,
    required double fieldOfView,
  }) {
    final (tx, ty, tz) = target._worldPosition;
    final (fx, fy, fz) = from._worldPosition;
    var dx = tx - fx;
    // The shorter way around the world.
    if (dx > 0.5) dx -= 1;
    if (dx < -0.5) dx += 1;
    final dy = ty - fy;
    final dz = tz - fz;
    final ground = math.sqrt(dx * dx + dy * dy);
    final distance = math.sqrt(ground * ground + dz * dz);
    if (distance == 0) {
      throw ArgumentError.value(from, 'from', 'must differ from the target');
    }
    final cameraToCenter =
        0.5 * height / math.tan(fieldOfView * degree2Radian / 2);
    return mln.CameraOptions(
      center: target.toMln(),
      centerAltitude: target.elev,
      zoom: math.log(cameraToCenter / (distance * 512)) / math.ln2,
      bearing: ground == 0 ? null : math.atan2(dx, -dy) / degree2Radian,
      pitch: math.atan2(ground, -dz) / degree2Radian,
    );
  }
}

/// The circumference of the earth at the equator in meters, as Web Mercator
/// takes it.
const double _earthCircumference = 2 * math.pi * 6378137;

extension on Geographic {
  /// This position in the map's world, which is 1 wide: (0, 0) is its
  /// northwest corner, and the altitude is in the same units at this
  /// latitude.
  (double, double, double) get _worldPosition {
    final meters = project(WGS84.webMercator.forward);
    return (
      meters.x / _earthCircumference + 0.5,
      0.5 - meters.y / _earthCircumference,
      elev / (_earthCircumference * math.cos(lat * degree2Radian)),
    );
  }
}

/// Extension methods for the [CameraAnimation] class.
extension CameraAnimationExt on CameraAnimation {
  /// This animation in the C API.
  mln.AnimationOptions toMln() {
    final easing = curve.toMln();
    return switch (this) {
      CameraAnimationEase(:final duration) => mln.AnimationOptions(
        durationMs: duration.inMicroseconds / 1000,
        easing: easing,
      ),
      CameraAnimationFly(
        :final duration,
        :final speed,
        :final peakZoom,
        :final maxDuration,
      ) =>
        mln.AnimationOptions(
          durationMs: duration == null ? null : duration.inMicroseconds / 1000,
          velocity: duration == null ? speed : null,
          minZoom: peakZoom,
          maxDurationMs: maxDuration == null
              ? null
              : maxDuration.inMicroseconds / 1000,
          easing: easing,
        ),
    };
  }
}

/// Extension methods for a [MapOptions.boundsAnimation].
extension BoundsAnimationExt on CameraAnimationEase? {
  /// This animation as the `boundsAnimation` of the C API's map options,
  /// which a duration of 0 turns off.
  mln.AnimationOptions toMlnBoundsAnimation() =>
      this?.toMln() ?? const mln.AnimationOptions(durationMs: 0);
}

/// Extension methods for the [Cubic] class.
extension CubicExt on Cubic {
  /// This curve as a unit bezier of the C API.
  mln.UnitBezier toMln() => mln.UnitBezier(x1: a, y1: b, x2: c, y2: d);
}

/// Extension methods for the [mln.CameraChangePartFlag] class.
extension MlnCameraChangePartFlagExt on mln.CameraChangePartFlag {
  /// The parts of these flags as [CameraMovement]s.
  Set<CameraMovement> toCameraMovements() => {
    if (contains(mln.CameraChangePartFlag.pan)) CameraMovement.pan,
    if (contains(mln.CameraChangePartFlag.zoom)) CameraMovement.zoom,
    if (contains(mln.CameraChangePartFlag.bearing)) CameraMovement.rotate,
    if (contains(mln.CameraChangePartFlag.pitch)) CameraMovement.pitch,
  };
}

/// Extension methods for the [OfflineRegionDefinition] class.
extension OfflineRegionDefinitionExt on OfflineRegionDefinition {
  /// This region definition in the C API.
  mln.OfflineRegionDefinition toMln() => mln.OfflineRegionDefinition(
    styleUrl: styleUrl,
    minZoom: minZoom,
    maxZoom: maxZoom,
    pixelRatio: pixelRatio,
    includeIdeographs: includeIdeographs,
    shape: switch (this) {
      final OfflineTilePyramidRegionDefinition definition =>
        mln.OfflineRegionDefinitionShapeBounds(definition.bounds.toMln()),
      final OfflineGeometryRegionDefinition definition =>
        mln.OfflineRegionDefinitionShapeGeometry(
          jsonDecode(definition.geometry.toText()),
        ),
    },
  );
}

/// Extension methods for the [mln.LatLng] class.
extension MlnLatLngExt on mln.LatLng {
  /// This position as a [Geographic].
  Geographic toGeographic() => Geographic(lon: longitude, lat: latitude);
}

/// Extension methods for the [mln.ScreenPoint] class.
extension MlnScreenPointExt on mln.ScreenPoint {
  /// This screen location as an [Offset].
  Offset toOffset() => Offset(x, y);
}

/// Extension methods for the [mln.EdgeInsets] class.
extension MlnEdgeInsetsExt on mln.EdgeInsets {
  /// This padding as [EdgeInsets].
  EdgeInsets toEdgeInsets() => EdgeInsets.fromLTRB(left, top, right, bottom);
}

/// Extension methods for the [mln.Camera] class.
extension MlnCameraExt on mln.Camera {
  /// This camera as a [CameraPosition]. The native center is unwrapped to the
  /// visible world copy; the public camera wraps its longitude into
  /// [-180, 180).
  CameraPosition toCameraPosition() => CameraPosition(
    center: Geographic(
      lon: (center.longitude + 180) % 360 - 180,
      lat: center.latitude,
    ),
    zoom: zoom,
    bearing: bearing,
    pitch: pitch,
    roll: roll,
    focus: focus.toAlignment(),
    fieldOfView: fieldOfView,
    centerAltitude: centerAltitude,
  );
}

/// Extension methods for the [mln.LatLngBounds] class.
extension MlnLatLngBoundsExt on mln.LatLngBounds {
  /// These bounds as a [GeoBox], which wraps longitudes: bounds across the
  /// antimeridian get an east less than their west
  /// ([GeoBox.spansAntimeridian]), and bounds around the whole world span
  /// -180 to 180.
  GeoBox toGeoBox() {
    final west = southwest.longitude;
    final east = northeast.longitude;
    final world = east - west >= 360;
    return GeoBox(
      west: world ? -180 : west,
      south: southwest.latitude,
      east: world ? 180 : east,
      north: northeast.latitude,
    );
  }
}

/// Extension methods for the [mln.TileOperation] class.
extension MlnTileOperationExt on mln.TileOperation {
  /// This operation as a [MapTileOperation], or null for one that the plugin
  /// doesn't report.
  MapTileOperation? toMapTileOperation() => switch (this) {
    mln.TileOperation.requestedFromCache => .requestedFromCache,
    mln.TileOperation.requestedFromNetwork => .requestedFromNetwork,
    mln.TileOperation.loadFromNetwork => .loadFromNetwork,
    mln.TileOperation.loadFromCache => .loadFromCache,
    mln.TileOperation.startParse => .startParse,
    mln.TileOperation.endParse => .endParse,
    mln.TileOperation.error => .error,
    mln.TileOperation.cancelled => .cancelled,
    _ => null,
  };
}

/// Extension methods for the [mln.OfflineRegionStatus] class.
extension MlnOfflineRegionStatusExt on mln.OfflineRegionStatus {
  /// This status as an [OfflineRegionStatus].
  OfflineRegionStatus toOfflineRegionStatus() => OfflineRegionStatus(
    downloadState: downloadState == mln.OfflineRegionDownloadState.active
        ? OfflineRegionDownloadState.active
        : OfflineRegionDownloadState.inactive,
    completedResourceCount: completedResourceCount,
    completedResourceSize: completedResourceSize,
    completedTileCount: completedTileCount,
    completedTileSize: completedTileSize,
    requiredResourceCount: requiredResourceCount,
    requiredTileCount: requiredTileCount,
    requiredResourceCountIsPrecise: requiredResourceCountIsPrecise,
    complete: complete,
  );
}

/// Extension methods for the [mln.OfflineRegionExpiry] class.
extension MlnOfflineRegionExpiryExt on mln.OfflineRegionExpiry {
  /// This expiry as an [OfflineRegionExpiry].
  OfflineRegionExpiry toOfflineRegionExpiry() => OfflineRegionExpiry(
    staleAfter: switch (staleAfterUnixMs) {
      final ms? => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      null => null,
    },
    usableOfflineUntil: switch (usableOfflineUntilUnixMs) {
      final ms? => DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true),
      null => null,
    },
    staleResourceCount: staleResourceCount,
    unusableResourceCount: unusableResourceCount,
  );
}

/// Extension methods for the [mln.ResourceErrorReason] class.
extension MlnResourceErrorReasonExt on mln.ResourceErrorReason {
  /// This reason as an [OfflineResourceErrorReason].
  OfflineResourceErrorReason toOfflineResourceErrorReason() => switch (this) {
    mln.ResourceErrorReason.notFound => .notFound,
    mln.ResourceErrorReason.server => .server,
    mln.ResourceErrorReason.connection => .connection,
    mln.ResourceErrorReason.rateLimit => .rateLimit,
    _ => .other,
  };
}

/// Extension methods for the [mln.OfflineRegionInfo] class.
extension MlnOfflineRegionInfoExt on mln.OfflineRegionInfo {
  /// This region as an [OfflineRegion].
  OfflineRegion toOfflineRegion() => OfflineRegion(
    id: id,
    definition: switch (definition.shape) {
      mln.OfflineRegionDefinitionShapeUnknown(:final tag) =>
        throw UnsupportedError(
          'Offline region $id has a shape of unknown type $tag.',
        ),
      mln.OfflineRegionDefinitionShapeBounds(:final value) =>
        OfflineTilePyramidRegionDefinition(
          bounds: GeoBox(
            west: value.southwest.longitude,
            south: value.southwest.latitude,
            east: value.northeast.longitude,
            north: value.northeast.latitude,
          ),
          styleUrl: definition.styleUrl,
          minZoom: definition.minZoom,
          maxZoom: definition.maxZoom,
          pixelRatio: definition.pixelRatio,
          includeIdeographs: definition.includeIdeographs,
        ),
      mln.OfflineRegionDefinitionShapeGeometry(:final value) =>
        OfflineGeometryRegionDefinition(
          geometry: GeometryBuilder.parse(jsonEncode(value)),
          styleUrl: definition.styleUrl,
          minZoom: definition.minZoom,
          maxZoom: definition.maxZoom,
          pixelRatio: definition.pixelRatio,
          includeIdeographs: definition.includeIdeographs,
        ),
    },
    metadata: decodeRegionMetadata(metadata),
  );
}

/// Converts a resource kind of the C API.
extension MlnResourceKindExt on mln.ResourceKind {
  /// The [MapResourceKind] of this kind.
  MapResourceKind toMapResourceKind() => switch (this) {
    mln.ResourceKind.style => MapResourceKind.style,
    mln.ResourceKind.source => MapResourceKind.source,
    mln.ResourceKind.tile => MapResourceKind.tile,
    mln.ResourceKind.glyphs => MapResourceKind.glyphs,
    mln.ResourceKind.spriteImage => MapResourceKind.spriteImage,
    mln.ResourceKind.spriteJson => MapResourceKind.spriteJson,
    mln.ResourceKind.image => MapResourceKind.image,
    _ => MapResourceKind.unknown,
  };
}

/// Converts a request change to the C API.
extension RequestChangeExt on RequestChange {
  /// The response of a resource transform that makes this change.
  mln.ResourceTransformResponse toMln() => mln.ResourceTransformResponse(
    url: url ?? '',
    headers: [
      for (final MapEntry(:key, :value) in headers.entries)
        mln.HttpHeader(name: key, value: value),
    ],
  );
}

/// Extension methods for [PointerDeviceKind].
extension PointerDeviceKindExt on PointerDeviceKind {
  /// The kind of a pointer of the gesture recognizer, which tells touch
  /// slops from mouse slops.
  mln.PointerKind toMln() => switch (this) {
    PointerDeviceKind.mouse => mln.PointerKind.mouse,
    PointerDeviceKind.stylus ||
    PointerDeviceKind.invertedStylus => mln.PointerKind.pen,
    _ => mln.PointerKind.touch,
  };
}

/// Extension methods for [GestureAnchor].
extension GestureAnchorExt on GestureAnchor {
  /// This anchor in the C API.
  mln.GestureAnchor toMln() => switch (this) {
    GestureAnchor.focalPoint => mln.GestureAnchor.focalPoint,
    GestureAnchor.cameraCenter => mln.GestureAnchor.cameraCenter,
  };
}

/// Extension methods for [MapGestures].
extension MapGesturesExt on MapGestures {
  /// The options of the map's gesture recognizer for these gestures and
  /// [movements]. The eases of discrete steps keep the recognizer's
  /// defaults, and the glide after a release is a map option,
  /// [MapOptions.momentum]. The recognizer reports double taps without
  /// zooming: the map zooms itself, after asking `onDoubleClick`, and only
  /// for double taps of the primary button. The scroll wheel and the
  /// keyboard are the detector's own. A drag pans by [mouseDrag]: in
  /// [CooperativeGestures], the detector keeps a lone touch from panning.
  ///
  /// mln-rs rejects the whole options for a negative double tap interval or
  /// a long press that isn't positive, which the const [GestureMetrics]
  /// can't assert, so they are asserted here and clamped in release builds.
  mln.GestureOptions toMln(MapMovements movements) {
    assert(
      !metrics.doubleTapInterval.isNegative,
      'GestureMetrics.doubleTapInterval must not be negative',
    );
    assert(
      metrics.longPressDuration > Duration.zero,
      'GestureMetrics.longPressDuration must be positive',
    );
    final pinch = this.pinch;
    final secondaryDrag = this.secondaryDrag;
    final twoFingerDrag = this.twoFingerDrag;
    final doubleTapDrag = this.doubleTapDrag;
    final twoFingerTap = this.twoFingerTap;
    final boxZoom = this.boxZoom;
    return mln.GestureOptions(
      axes: mln.GestureAxes(
        pan: movements.pan,
        zoom: movements.zoom,
        bearing: movements.rotate,
        pitch: movements.pitch,
      ),
      gestures: mln.GestureBehaviorOptions(
        drag: mln.GestureDragOptions(
          pan: mouseDrag != null,
          rotateBearingPerPx: secondaryDrag?.bearingPerPixel,
          rotatePitchPerPx: secondaryDrag?.pitchPerPixel,
          rotateAnchor: secondaryDrag?.anchor.toMln(),
        ),
        pinch: mln.GesturePinchOptions(
          pan: pinch != null,
          zoom: pinch != null,
          rotate: pinch != null,
          pitch: twoFingerDrag != null,
          rotateDuringZoom: pinch?.rotateDuringZoom,
          zoomAnchor: pinch?.zoomAnchor.toMln(),
          rotateAnchor: pinch?.rotateAnchor.toMln(),
          pitchPerPx: twoFingerDrag?.pitchPerPixel,
        ),
        tapDrag: mln.GestureTapDragOptions(
          enabled: doubleTapDrag != null,
          zoomPerPx: doubleTapDrag?.zoomPerPixel,
          anchor: doubleTapDrag?.anchor.toMln(),
        ),
        doubleTap: const mln.GestureTapZoomOptions(enabled: false),
        twoFingerTap: mln.GestureTapZoomOptions(
          enabled: twoFingerTap != null,
          zoomLevels: twoFingerTap?.zoomLevels,
          anchor: twoFingerTap?.anchor.toMln(),
        ),
        boxZoom: mln.GestureBoxZoomOptions(
          enabled: boxZoom != null,
          durationMs: boxZoom == null
              ? null
              : boxZoom.duration.inMicroseconds / 1000,
        ),
      ),
      metrics: mln.GestureMetrics(
        touchSlop: metrics.touchSlop,
        pointerSlop: metrics.mouseSlop,
        doubleTapSlop: metrics.doubleTapSlop,
        doubleTapIntervalMs: math.max(
          0,
          metrics.doubleTapInterval.inMicroseconds / 1000,
        ),
        longPressMs: math.max(
          1,
          metrics.longPressDuration.inMicroseconds / 1000,
        ),
        pinchZoomThreshold: pinch?.zoomThreshold,
        pinchRotateThreshold: pinch?.rotateThreshold,
        pinchPitchSlop: twoFingerDrag?.slop,
      ),
    );
  }
}

/// Decodes region metadata, which regions from other databases may store as
/// anything but a JSON object.
Map<String, Object?> decodeRegionMetadata(Uint8List bytes) {
  if (bytes.isEmpty) return const {};
  try {
    final value = jsonDecode(utf8.decode(bytes));
    if (value is Map<String, Object?>) return value;
  } on FormatException {
    // Not JSON.
  }
  return const {};
}

/// Extension methods for [TileCoordinates].
extension TileCoordinatesExt on TileCoordinates {
  /// This tile in the C API.
  mln.CanonicalTileId toMln() => mln.CanonicalTileId(z: z, x: x, y: y);
}

/// Extension methods for the [mln.CanonicalTileId] class.
extension MlnCanonicalTileIdExt on mln.CanonicalTileId {
  /// This tile as [TileCoordinates].
  TileCoordinates toTileCoordinates() => TileCoordinates(z: z, x: x, y: y);
}

/// Extension methods for [SourceTileSelection].
extension SourceTileSelectionExt on SourceTileSelection {
  /// This selection in the C API.
  mln.SourceTileSelection toMln() => switch (this) {
    SourceTileSelectionAll() => const mln.SourceTileSelection.all(),
    SourceTileSelectionTile(:final tile) => mln.SourceTileSelection.tile(
      tile.toMln(),
    ),
    SourceTileSelectionRegion(:final region) => mln.SourceTileSelection.region(
      region.toMln(),
    ),
  };
}

/// Extension methods for [TileScheme].
extension TileSchemeExt on TileScheme {
  /// This scheme in the C API.
  mln.StyleTileScheme toMln() => switch (this) {
    TileScheme.xyz => mln.StyleTileScheme.xyz,
    TileScheme.tms => mln.StyleTileScheme.tms,
  };
}

/// Extension methods for [SourceType].
extension SourceTypeExt on SourceType {
  /// The options of this source type in the C API.
  mln.PluginSourceTypeOptions toMln() => mln.PluginSourceTypeOptions(
    name: name,
    minZoom: minZoom.toDouble(),
    maxZoom: maxZoom.toDouble(),
    tileSize: tileSize,
    scheme: scheme.toMln(),
    bounds: bounds?.toMln(),
    attribution: attribution,
    kindOptions: switch (this) {
      GeometrySourceType(
        :final buffer,
        :final tolerance,
        :final clip,
        :final wrap,
      ) =>
        mln.PluginSourceTypeOptionsKindOptionsGeometry(
          mln.PluginGeometrySourceOptions(
            buffer: buffer,
            tolerance: tolerance,
            clip: clip,
            wrap: wrap,
          ),
        ),
      RasterSourceType() =>
        const mln.PluginSourceTypeOptionsKindOptionsRaster(),
      RasterDemSourceType(:final encoding) =>
        mln.PluginSourceTypeOptionsKindOptionsRasterDem(
          mln.PluginRasterDemSourceOptions(
            encoding: encoding is RasterDemTerrariumEncoding
                ? mln.StyleRasterDemEncoding.terrarium
                : mln.StyleRasterDemEncoding.mapbox,
          ),
        ),
    },
  );
}

/// Extension methods for [TileResponse].
extension TileResponseExt on TileResponse {
  /// This answer in the C API.
  mln.PluginTileResponse toMln() => switch (this) {
    TileResponseGeoJson(:final data) => mln.PluginTileResponse.geojson(
      mln.PluginTileJson(json: data.toJson()),
    ),
    TileResponseMvt(:final bytes) => mln.PluginTileResponse.mvt(
      mln.PluginTileBytes(bytes: bytes),
    ),
    TileResponseMlt(:final bytes) => mln.PluginTileResponse.mlt(
      mln.PluginTileBytes(bytes: bytes),
    ),
    TileResponseImage(:final bytes) => mln.PluginTileResponse.encodedImage(
      mln.PluginTileBytes(bytes: bytes),
    ),
    TileResponseEmpty() => const mln.PluginTileResponse.empty(
      mln.PluginTileTimes(),
    ),
    TileResponseMissing() => const mln.PluginTileResponse.missing(),
  };
}
