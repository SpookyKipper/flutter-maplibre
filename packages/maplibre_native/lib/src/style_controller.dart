import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Implementation of the [StyleController] on the MapLibre Native C API.
///
/// Sources and layers reach the map as style JSON, the form the C API takes
/// them in.
class StyleControllerNative extends StyleController
    with StyleStateMixin
    implements StyleBackend {
  /// Creates a style controller for a map.
  StyleControllerNative(this._map, {required this.placementTransitions});

  final mln.MapHandle _map;

  /// Switches label placement transitions, a setting of the map, which
  /// [setPlacementTransitions] sets for this style.
  final Future<void> Function({required bool enabled}) placementTransitions;

  @override
  Future<void> setPlacementTransitions({required bool enabled}) async {
    if (_replaced) return;
    await placementTransitions(enabled: enabled);
  }

  @override
  late final StyleSources sources = StyleSources(this, layers: () => layers);

  @override
  late final StyleLayers layers = StyleLayers(this, sources: sources);

  List<String> _cachedAttributions = const [];
  var _disposed = false;

  /// A newer style was set on the map, so the map's style commands no
  /// longer reach this one. A controller that was replaced while it loaded
  /// never becomes the style of the map.
  bool get replaced => _replaced;
  bool get _replaced => _disposed || _replacedByNewer;
  var _replacedByNewer = false;

  /// Called when a newer style is set on the map, before its load is queued.
  void markReplaced() {
    _replacedByNewer = true;
    layers.markReplaced();
    sources.markReplaced();
    markStyleStateReplaced();
  }

  /// Fills [layers] and [sources] from the style that the map loaded, and
  /// reads its attributions.
  Future<void> load() async {
    final style = await _map.getLoadedStyleJson();
    if (_replaced) return;
    if (style case {'sources': final Map<String, Object?> styleSources}) {
      sources.load(styleSources);
    }
    if (style case {'layers': final List<Object?> styleLayers}) {
      layers.load(styleLayers.whereType<Map<String, Object?>>());
    }
    if (style case final Map<String, Object?> style) loadStyleState(style);
    await refreshAttributions();
  }

  @override
  Future<void> batch(void Function() updates) => _group(updates);

  /// Runs [updates] in one command group, so that their changes show in one
  /// frame, and returns the end of the group, which completes once the map
  /// ran every command of the group. If [updates] throws, the group still
  /// ends and the error is rethrown.
  Future<mln.CommandCompletion> _group(void Function() updates) {
    _map.discarding.beginCommandGroup();
    try {
      updates();
    } catch (_) {
      _send(_map.endCommandGroup(), 'Ending a batch');
      rethrow;
    }
    return _map.endCommandGroup();
  }

  /// Sends [command], a change that nobody waits for. The map runs it in
  /// order with the other commands. If it fails, the failure goes to the map
  /// log as [change], since there is no caller to throw to. Failures after
  /// a newer style was set are dropped: the command reached that style.
  void _send(Future<mln.CommandCompletion> command, String change) {
    command.then<void>(
      (_) {},
      onError: (Object error) {
        if (_replaced) return;
        logError(MapLogCategory.style, '$change failed: $error');
      },
    );
  }

  @override
  Future<void> addSource(Source source) async {
    if (source is ImageSourceBytes || source is ImageSourceProvider) {
      return _addImageSourceImage(source as ImageSource);
    }
    final json = source.toJson();
    if (json == null) {
      throw UnimplementedError(
        'The source is not supported: ${source.runtimeType}',
      );
    }
    await _map.addStyleSourceJson(source.id, json);
    if (source case GeoJsonSource(synchronousTiling: true)) {
      try {
        await _map.setStyleSourceOptions(
          source.id,
          const mln.StyleSourceOptions(synchronousTiling: true),
        );
      } catch (_) {
        // The collection takes the source out again, so the map must too.
        _send(
          _map.removeStyleSource(source.id),
          'Removing the GeoJSON source "${source.id}"',
        );
        rethrow;
      }
    }
    // Sources with inline tiles know their attribution now; a TileJSON source
    // reports it with a source change once its TileJSON loads.
    await refreshAttributions();
  }

  /// Adds an image source with decoded pixels, since the style JSON of an
  /// image source only takes a URL. Decoding takes a while, so the source
  /// starts without an image: calls after this one must find it on the map.
  Future<void> _addImageSourceImage(ImageSource source) async {
    await _map.addStyleSourceJson(source.id, {
      'type': 'image',
      'coordinates': source.coordinates.toJson(),
    });
    try {
      await _setImagePixels(source);
    } catch (_) {
      // The collection takes the source out again.
      if (_isCurrent(source)) {
        _send(
          _map.removeStyleSource(source.id),
          'Removing the image source "${source.id}"',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> setImageSourceImage(ImageSource source) async {
    if (source case ImageSourceUrl(:final url)) {
      await _map.updateImageSource(source.id, mln.ImageSourceOptions(url: url));
      return;
    }
    await _setImagePixels(source);
  }

  /// Whether [source] is still the one on the map: it may have been
  /// removed or replaced meanwhile, and a new style on the map takes the
  /// image of this one nowhere. Moving its corners keeps the image.
  bool _isCurrent(ImageSource source) =>
      !_replaced &&
      switch ((source, sources[source.id])) {
        (ImageSourceBytes(:final bytes), ImageSourceBytes(bytes: final now)) =>
          identical(bytes, now),
        (
          ImageSourceProvider(:final image),
          ImageSourceProvider(image: final now),
        ) =>
          identical(image, now),
        _ => false,
      };

  /// Decodes the image of [source] and gives its pixels to the image source
  /// on the map, unless another image replaced it meanwhile.
  Future<void> _setImagePixels(ImageSource source) async {
    final image = switch (source) {
      ImageSourceBytes(:final bytes) => await _decodeImage(bytes),
      ImageSourceProvider(:final image) => await resolveImageProvider(image),
      ImageSourceUrl() => throw ArgumentError.value(source, 'source'),
    };
    final mln.PremultipliedRgba8Image pixels;
    try {
      pixels = await _premultipliedImage(image, source.id);
    } finally {
      image.dispose();
    }
    if (_isCurrent(source)) {
      await _map.updateImageSource(
        source.id,
        mln.ImageSourceOptions(image: pixels),
      );
    }
  }

  @override
  Future<void> addLayer(
    Map<String, Object?> json, {
    String? belowLayerId,
  }) async {
    await _map.addStyleLayerJson(json, beforeLayerId: belowLayerId);
  }

  @override
  Future<void> removeLayer(String id) =>
      _checkUnlessMissing(_map.removeStyleLayer(id));

  @override
  Future<void> moveLayer(String id, {String? belowLayerId}) async {
    await _map.moveStyleLayer(id, beforeLayerId: belowLayerId);
  }

  // The command runs in order with later ones, so an animation doesn't wait
  // for each frame's update.
  @override
  void setLayerProperty(
    String layerId,
    String name,
    Object? value, {
    required bool layout,
  }) => _send(
    _map.setStyleLayerProperty(layerId, name, value),
    'Setting "$name" of the layer "$layerId"',
  );

  @override
  void setFilter(String layerId, Object? filter) => _send(
    _map.setStyleLayerProperty(layerId, 'filter', filter),
    'Setting the filter of the layer "$layerId"',
  );

  @override
  void setZoomRange(String layerId, double minZoom, double maxZoom) {
    final change = 'Setting the zoom range of the layer "$layerId"';
    _send(_map.setStyleLayerProperty(layerId, 'minzoom', minZoom), change);
    _send(_map.setStyleLayerProperty(layerId, 'maxzoom', maxZoom), change);
  }

  @override
  Future<void> removeSource(String id) async {
    await _checkUnlessMissing(_map.removeStyleSource(id));
    await refreshAttributions();
  }

  @override
  Future<void> setGeoJsonData(String id, GeoJsonData data) async {
    try {
      // The map prepares the data in the background.
      await _map.setGeoJsonSourceData(id, mln.JsonDocument.text(data.toJson()));
    } on mln.MaplibreException catch (error) {
      // Newer data for the source replaced this data before it was ready.
      if (error.status != mln.Status.cancelled) rethrow;
    }
  }

  @override
  Future<void> setGeoJsonUrl(String id, String url) async {
    await _map.setGeoJsonSourceData(id, mln.JsonDocument.url(url));
  }

  @override
  Future<void> setImageCoordinates(String id, LngLatQuad coordinates) async {
    await _map.updateImageSource(
      id,
      mln.ImageSourceOptions(
        coordinates: [
          for (final corner in [
            coordinates.topLeft,
            coordinates.topRight,
            coordinates.bottomRight,
            coordinates.bottomLeft,
          ])
            corner.toMln(),
        ],
      ),
    );
  }

  @override
  Future<void> setTiles(
    String id,
    List<String> tiles,
    Map<String, Object?> specification,
  ) => _replaceTileSource(id, specification);

  @override
  Future<void> invalidateSourceTiles(
    String id,
    SourceTileSelection tiles,
  ) async {
    await _map.invalidateSourceTiles(id, tiles.toMln());
  }

  @override
  Future<void> setTileJsonUrl(
    String id,
    String url,
    Map<String, Object?> specification,
  ) => _replaceTileSource(id, specification);

  /// The C API can't change the tiles or URL of a source, so this removes the
  /// layers that use the source, swaps the source and adds the layers back at
  /// their positions, all in one command group. The layer objects stay
  /// attached; their JSON is what goes back to the map.
  Future<void> _replaceTileSource(
    String id,
    Map<String, Object?> specification,
  ) async {
    final all = layers.toList();
    bool usesSource(StyleLayer layer) => layer.toJson()['source'] == id;
    late final Future<void> added;
    final group = _group(() {
      for (final layer in all.where(usesSource)) {
        _send(
          _map.removeStyleLayer(layer.id),
          'Removing the layer "${layer.id}" to replace its source',
        );
      }
      _send(_map.removeStyleSource(id), 'Removing the source "$id"');
      added = _map.addStyleSourceJson(id, specification);
      // From the top, so that the layer above each one is already back.
      for (var index = all.length - 1; index >= 0; index--) {
        final layer = all[index];
        if (!usesSource(layer)) continue;
        _send(
          _map.addStyleLayerJson(
            layer.toJson(),
            beforeLayerId: index + 1 < all.length ? all[index + 1].id : null,
          ),
          'Adding the layer "${layer.id}" back after replacing its source',
        );
      }
    });
    _send(group, 'Replacing the source "$id"');
    await added;
    await refreshAttributions();
  }

  @override
  void setFeatureState(FeatureRef feature, Map<String, Object?> state) => _send(
    _map.setFeatureState(feature.toMln(), state),
    'Setting the feature state of $feature',
  );

  @override
  void removeFeatureState(
    String sourceId, {
    String? sourceLayer,
    Object? id,
    String? key,
  }) {
    final selector = id == null
        ? mln.FeatureStateSelector(
            sourceId: sourceId,
            sourceLayerId: sourceLayer ?? '',
          )
        : FeatureRef(
            sourceId: sourceId,
            id: id,
            sourceLayer: sourceLayer,
          ).toMln();
    _send(
      _map.removeFeatureState(selector.copyWith(stateKey: key ?? '')),
      'Removing feature state of the source "$sourceId"',
    );
  }

  @override
  void setGlobalStateProperty(String name, Object? value) => _send(
    _map.setGlobalStateProperty(name, value),
    'Setting the global state "$name"',
  );

  @override
  void setTransition(StyleTransition transition) => _send(
    _map.setStyleRootProperty('transition', {
      'duration': transition.duration.inMicroseconds / 1000,
      'delay': transition.delay.inMicroseconds / 1000,
    }),
    'Setting the transition',
  );

  @override
  Future<void> addImage(
    String id,
    Uint8List bytes, {
    double pixelRatio = 1,
    StyleImageOptions options = const StyleImageOptions(),
  }) async {
    if (_replaced) return;
    final image = await _decodeImage(bytes);
    try {
      await addImageFromUiImage(
        id: id,
        image: image,
        pixelRatio: pixelRatio,
        options: options,
      );
    } finally {
      image.dispose();
    }
  }

  /// Decodes the first frame of the encoded image [bytes].
  static Future<ui.Image> _decodeImage(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes);
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }

  /// The pixels of [image] in the form the C API takes.
  static Future<mln.PremultipliedRgba8Image> _premultipliedImage(
    ui.Image image,
    String id,
  ) async {
    // rawRgba is premultiplied RGBA8.
    final data = await image.toByteData();
    if (data == null) {
      throw StateError('Failed to read the pixels of the image "$id".');
    }
    return mln.PremultipliedRgba8Image(
      width: image.width,
      height: image.height,
      stride: image.width * 4,
      pixels: Uint8List.sublistView(data),
    );
  }

  @override
  Future<void> addImageFromUiImage({
    required String id,
    required ui.Image image,
    double pixelRatio = 1,
    StyleImageOptions options = const StyleImageOptions(),
  }) async {
    if (_replaced) return;
    final pixels = await _premultipliedImage(image, id);
    // A new style can be set on the map while the pixels are read.
    if (_replaced) return;
    await _map.setStyleImage(id, pixels, options: options.toMln(pixelRatio));
  }

  @override
  Future<void> removeImage(String id) async {
    // The image of a style that went away: the id may be taken on the style
    // that replaced it.
    if (_replaced) return;
    await _checkUnlessMissing(_map.removeStyleImage(id));
  }

  @override
  Future<bool> hasImage(String id) async {
    if (_replaced) return false;
    return await _map.getStyleImage(id) != null;
  }

  @override
  Future<StyleImage?> getImage(String id) async {
    if (_replaced) return null;
    return (await _map.getStyleImage(id))?.toStyleImage();
  }

  @override
  Future<void> updateImage(String id, Uint8List bytes) async {
    if (_replaced) return;
    final image = await _decodeImage(bytes);
    try {
      await updateImageFromUiImage(id: id, image: image);
    } finally {
      image.dispose();
    }
  }

  /// The C API replaces an image of the same id, so this sets it again with
  /// the pixel ratio and options it has.
  @override
  Future<void> updateImageFromUiImage({
    required String id,
    required ui.Image image,
  }) async {
    if (_replaced) return;
    final old = await _map.getStyleImage(id);
    if (old == null) throw StateError('The style has no image "$id".');
    if (old.width != image.width || old.height != image.height) {
      throw ArgumentError('The image "$id" is ${old.width} × ${old.height}.');
    }
    final pixels = await _premultipliedImage(image, id);
    if (_replaced) return;
    await _map.setStyleImage(
      id,
      pixels,
      options: mln.StyleImageOptions(
        pixelRatio: old.pixelRatio,
        sdf: old.sdf,
        stretchX: old.stretchX,
        stretchY: old.stretchY,
        content: old.content,
        textFitWidth: old.textFitWidth,
        textFitHeight: old.textFitHeight,
        keepUnused: old.keepUnused,
      ),
    );
  }

  /// Removing what the style lacks is not an error on other platforms.
  Future<void> _checkUnlessMissing(
    Future<mln.CommandCompletion> command,
  ) async {
    try {
      await command;
    } on mln.MaplibreException catch (error) {
      if (error.status != mln.Status.notFound) rethrow;
    }
  }

  /// Reads the attributions that the sources of the map learned from their
  /// TileJSON into [sources], and refreshes the cached attributions.
  Future<List<String>> refreshAttributions() async {
    if (_replaced) return _cachedAttributions;
    final listed = await _map.listStyleSources();
    if (_replaced) return _cachedAttributions;
    final infos = [
      if (listed case final Map<String, Object?> listed)
        for (final MapEntry(:key, :value) in listed.entries)
          if (value case final Map<String, Object?> json) (key, json),
    ];
    for (final (id, json) in infos) {
      // A source of a TileJSON URL reports the attribution of its TileJSON,
      // but the zooms and bounds of its own JSON; see `ffi-gaps.md`.
      if (json['url'] is! String) continue;
      sources.applyTileJson(id, attribution: json['attribution'] as String?);
    }
    final attributions = List<String>.unmodifiable([
      for (final (_, json) in infos)
        if (json['attribution'] case final String attribution
            when attribution.isNotEmpty)
          attribution,
    ]);
    if (listEquals(attributions, _cachedAttributions)) {
      return _cachedAttributions;
    }
    _cachedAttributions = attributions;
    if (!_disposed) notifyAttributionsChanged();
    return attributions;
  }

  @override
  List<String> get attributions => _cachedAttributions;

  @override
  void setProjection(Expression<MapProjection> projection) {
    if (_replaced) return;
    _send(
      _map.setStyleRootProperty('projection', {'type': projection.toJson()}),
      'Setting the projection',
    );
  }

  @override
  void setRootProperty(String name, Map<String, Object?>? json) {
    if (_replaced) return;
    _send(_map.setStyleRootProperty(name, json), 'Setting the $name');
  }

  @override
  void dispose() {
    _disposed = true;
    _cachedAttributions = const [];
    // The collections take no further change, and forget the style.
    markReplaced();
    layers.dispose();
    sources.dispose();
    super.dispose();
  }
}
