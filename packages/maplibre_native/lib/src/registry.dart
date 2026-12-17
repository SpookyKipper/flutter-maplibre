import 'dart:async';

import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Whether [sharedRegistry] built the registry.
var _built = false;
mln.RegistryHandle? _registry;

/// The registry of every runtime: the built-in types and the source types
/// of [MapLibreRegistry], built at the first call. Null when the app added
/// no source type, so that runtimes use the library's default registry.
///
/// The registry lives as long as the isolate. Its registrations hold Dart
/// callbacks of this isolate, so a hot restart, which starts a new isolate,
/// builds a new one.
mln.RegistryHandle? sharedRegistry() {
  if (_built) return _registry;
  final types = MapLibreRegistry.build();
  if (types.isNotEmpty) {
    final builder = mln.RegistryBuilderHandle.create(true);
    try {
      for (final type in types) {
        builder.registerSourceType(type.toMln(), _handlerOf(type));
      }
      _registry = builder.build();
    } finally {
      builder.dispose();
    }
  }
  _built = true;
  return _registry;
}

/// The callbacks of [type], which answer its tile requests on this isolate.
mln.PluginSourceHandler _handlerOf(SourceType type) {
  // The open requests by source and tile, for the cancellations.
  final pending = <(String, TileCoordinates), Set<TileRequest>>{};
  return mln.PluginSourceHandler(
    fetchTile: (info, handle) {
      final options = switch (info.optionsJson) {
        final Map<String, Object?> json => json,
        _ => const <String, Object?>{},
      };
      final request = TileRequest(
        sourceId: info.sourceId,
        options: options,
        tile: info.tileId.toTileCoordinates(),
        scheme: switch (options['scheme']) {
          'tms' => TileScheme.tms,
          'xyz' => TileScheme.xyz,
          _ => type.scheme,
        },
      );
      final key = (request.sourceId, request.tile);
      pending.putIfAbsent(key, () => {}).add(request);
      unawaited(
        _answer(type, request, handle, () {
          final requests = pending[key];
          if (requests == null) return;
          requests.remove(request);
          if (requests.isEmpty) pending.remove(key);
        }),
      );
    },
    cancelTile: (info) {
      final key = (info.sourceId, info.tileId.toTileCoordinates());
      for (final request in pending.remove(key) ?? const <TileRequest>{}) {
        request.markCancelled();
      }
    },
  );
}

/// Answers [handle] with what [type] loads for [request], or with the error
/// it fails with, which the map logs. A cancelled request is dropped.
Future<void> _answer(
  SourceType type,
  TileRequest request,
  mln.TileRequestHandle handle,
  void Function() done,
) async {
  mln.PluginTileResponse response;
  try {
    response = (await type.loadTile(request)).toMln();
  } on Object catch (error) {
    // The map logs the failed tile with this message.
    response = mln.PluginTileResponse.error(
      mln.PluginTileError(message: '$error'),
    );
  } finally {
    done();
  }
  if (request.isCancelled) {
    handle.dispose();
    return;
  }
  try {
    handle.deliver(response);
  } on Object catch (error) {
    logError(
      MapLogCategory.style,
      'The map rejected the tile ${request.tile.z}/${request.tile.x}/'
      '${request.tile.y} of the source "${request.sourceId}": $error',
    );
  }
}
