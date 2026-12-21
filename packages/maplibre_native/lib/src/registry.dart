import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/logging.dart';
import 'package:maplibre_native/src/mln.dart' as mln;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// Whether [sharedRegistry] built the registry.
var _built = false;
mln.RegistryHandle? _registry;

/// The error that building the registry failed with, which every later call
/// of [sharedRegistry] throws again.
(Object, StackTrace)? _failure;

/// The registry of every runtime: the built-in types, the source types of
/// [MapLibreRegistry] and the layer types, expressions and projections of
/// its plugins, built at the first call. Null when the app added neither a
/// source type nor an available plugin, so that runtimes use the library's
/// default registry.
///
/// A plugin that fails to load is logged and left out; the others and the
/// source types still work.
///
/// If the build fails, this and every later call throw the same error,
/// without building again: the source types can't change any more.
///
/// The registry lives as long as the isolate. Its registrations hold Dart
/// callbacks of this isolate, so a hot restart, which starts a new isolate,
/// builds a new one.
mln.RegistryHandle? sharedRegistry() {
  if (_failure case (final error, final stackTrace)) {
    Error.throwWithStackTrace(error, stackTrace);
  }
  if (_built) return _registry;
  final types = PlatformRegistry.build();
  final plugins = [
    // Web loads no native library, so an entry point can't exist there.
    if (!kIsWeb)
      for (final plugin in PlatformRegistry.plugins)
        if (plugin.entryPoint case final entryPoint?) (plugin, entryPoint),
  ];
  if (types.isNotEmpty || plugins.isNotEmpty) {
    try {
      final builder = mln.RegistryBuilderHandle.create(true);
      try {
        for (final type in types) {
          builder.registerSourceType(type.toMln(), _handlerOf(type));
        }
        for (final (plugin, entryPoint) in plugins) {
          _loadPlugin(builder, plugin, entryPoint);
        }
        _registry = builder.build();
      } finally {
        builder.dispose();
      }
    } on Object catch (error, stackTrace) {
      _failure = (error, stackTrace);
      rethrow;
    }
  }
  _built = true;
  return _registry;
}

/// Loads [plugin] from its [entryPoint] into [builder], or logs why it
/// can't, such as a plugin built for another revision of mln-rs.
void _loadPlugin(
  mln.RegistryBuilderHandle builder,
  MapLibrePlugin plugin,
  int entryPoint,
) {
  try {
    builder.loadPlugin(
      mln.PluginModule.entryPoint(
        mln.PluginEntryPointModule(
          entry: mln.NativePointer(entryPoint),
          config: plugin.config,
        ),
      ),
    );
  } on Object catch (error) {
    PlatformRegistry.markFailed(plugin);
    logError(
      MapLogCategory.style,
      'The plugin "${plugin.name}" failed to load, so maps run without it: '
      '$error',
    );
  }
}

/// The callbacks of [type], which answer its tile requests on this isolate.
mln.PluginSourceHandler _handlerOf(SourceType type) {
  // The open requests by source and tile, for the cancellations. The cancel
  // info names no map or request, so a cancel marks the requests of every
  // map with a source of the same id (see ffi-gaps.md).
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
      pending.remove(key)?.forEach(PlatformRegistry.markCancelled);
    },
  );
}

/// Answers [handle] with what [type] loads for [request], or with the error
/// it fails with, which the map logs.
///
/// A cancelled request is answered too: the cancel may have come from
/// another map with a source of the same id, and the map that cancelled it
/// ignores the answer.
Future<void> _answer(
  SourceType type,
  TileRequest request,
  mln.TileRequestHandle handle,
  void Function() done,
) async {
  mln.PluginTileResponse response;
  try {
    response = (await PlatformRegistry.loadTile(type, request)).toMln();
  } on Object catch (error) {
    // The map logs the failed tile with this message.
    response = mln.PluginTileResponse.error(
      mln.PluginTileError(message: '$error'),
    );
  } finally {
    done();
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
