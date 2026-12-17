import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:maplibre_native/src/extensions.dart';
import 'package:maplibre_native/src/mln.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    as pi
    show ResourceProvider, ResourceRequest;
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart'
    show MapLibreNetwork;

/// Makes [runtime] serve its requests through
/// [MapLibreNetwork.resourceProvider], send them through
/// [MapLibreNetwork.requestTransform] and follow [MapLibreNetwork.offline],
/// also after they change.
///
/// The caller releases [runtime] if this throws.
Future<void> useNetworkSettings(RuntimeHandle runtime) async {
  _applyNetworkMode();
  if (!_listensToMode) {
    MapLibreNetwork.changes.addListener(_applyNetworkMode);
    _listensToMode = true;
  }
  // Known before the first settings are applied, so a change meanwhile
  // reaches it too. Its commands run in order, so the latest settings win.
  _runtimes
    ..removeWhere((runtime) => runtime.isClosed)
    ..add(runtime);
  if (!_listensToNetwork) {
    MapLibreNetwork.changes.addListener(_onNetworkChanged);
    _listensToNetwork = true;
    _appliedTransform = MapLibreNetwork.requestTransform != null;
    _appliedProvider = MapLibreNetwork.resourceProvider;
  }
  try {
    // A new runtime has no transform and no provider, so it only needs the
    // ones that are set.
    await Future.wait([
      if (_appliedTransform) _applyTransform(runtime),
      if (_appliedProvider != null) _applyProvider(runtime),
    ]);
  } on Object {
    _runtimes.remove(runtime);
    rethrow;
  }
}

/// The runtimes that [useNetworkSettings] got, to apply [MapLibreNetwork]
/// changes to. Closed ones are dropped at the next change or creation.
final _runtimes = <RuntimeHandle>{};
var _listensToNetwork = false;

/// Whether the runtimes have a transform, so that a change of another
/// setting, or of the transform for another one, sends nothing.
var _appliedTransform = false;

/// The provider whose routes the runtimes have, so that a change of another
/// setting sends nothing.
pi.ResourceProvider? _appliedProvider;

void _onNetworkChanged() {
  final transform = MapLibreNetwork.requestTransform != null;
  final provider = MapLibreNetwork.resourceProvider;
  final changes = [
    if (transform != _appliedTransform) _applyTransform,
    if (provider != _appliedProvider) _applyProvider,
  ];
  if (changes.isEmpty) return;
  _appliedTransform = transform;
  _appliedProvider = provider;
  _runtimes.removeWhere((runtime) => runtime.isClosed);
  for (final runtime in _runtimes) {
    for (final apply in changes) {
      _report(runtime, apply(runtime));
    }
  }
}

void _report(RuntimeHandle runtime, Future<void> applied) => unawaited(
  applied.catchError((Object error, StackTrace stack) {
    // A runtime that closed meanwhile needs no settings.
    if (runtime.isClosed) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'maplibre',
        context: ErrorDescription('while applying the network settings'),
      ),
    );
  }),
);

/// Sets the transform on [runtime] while [MapLibreNetwork.requestTransform]
/// is set, or clears it. The transform reads the callback for each request,
/// so only whether there is one matters. It waits for Dart on every
/// request, so it is only set while there is one.
Future<void> _applyTransform(RuntimeHandle runtime) =>
    runtime.setResourceTransform(
      transform: _appliedTransform
          ? const ResourceTransform(callback: _transformResource)
          : null,
    );

/// Sets a provider with the routes of [MapLibreNetwork.resourceProvider] on
/// [runtime], or clears it. Requests that no route matches never wait for
/// Dart, and without a provider none do.
Future<void> _applyProvider(RuntimeHandle runtime) {
  final provider = _appliedProvider;
  return runtime.setResourceProvider(
    provider: provider == null
        ? null
        : ResourceProvider(
            routes: [for (final route in provider.routes) route.toMln()],
            callback: (info, request) =>
                unawaited(_provide(provider, info, request)),
          ),
  );
}

/// Answers [request] with what [provider] returns for it.
Future<void> _provide(
  pi.ResourceProvider provider,
  ResourceRequestInfo info,
  ResourceRequestHandle request,
) async {
  final response = await MapLibreNetwork.provideResource(
    provider,
    pi.ResourceRequest(
      url: info.requestedUrl,
      kind: info.kind.toMapResourceKind(),
      range: info.range?.toResourceRange(),
      isCancelled: () => !request.isClosed && request.isCancelled(),
      whenCancelled: () => _whenCancelled(request),
    ),
  );
  try {
    // A map asks again each time it needs the resource, but an offline
    // region keeps what it downloads.
    request.complete(
      response.toMln(store: info.usage == ResourceUsage.offline),
    );
  } on MaplibreException catch (error) {
    // The library cancelled the request meanwhile, such as for a tile that
    // left the view, and drops the answer.
    if (error.status == Status.invalidState) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        library: 'maplibre',
        context: ErrorDescription('while providing ${info.requestedUrl}'),
      ),
    );
  }
}

/// Completes once the library cancels [request], and never if it answers
/// it first.
Future<void> _whenCancelled(ResourceRequestHandle request) {
  final cancelled = Completer<void>();
  void cancel() {
    if (!cancelled.isCompleted) cancelled.complete();
  }

  // An answered request can't be cancelled any more.
  if (request.isClosed) return cancelled.future;
  final already = request.setCancelCallback(
    ResourceRequestCancelHandler(callback: cancel),
  );
  if (already) cancel();
  return cancelled.future;
}

void _transformResource(
  ResourceKind kind,
  String url,
  ResourceTransformRequestHandle request,
) => unawaited(_answer(kind, url, request));

Future<void> _answer(
  ResourceKind kind,
  String url,
  ResourceTransformRequestHandle request,
) async {
  final change = await MapLibreNetwork.transformRequest(
    url,
    kind.toMapResourceKind(),
  );
  try {
    request.complete(response: change?.toMln());
  } on MaplibreException catch (error) {
    // The library cancelled the request while the transform ran, as it does
    // with tiles that left the view. An answer ends the request whatever
    // its outcome, so a rejected URL or header can't be answered again.
    if (error.status == Status.invalidState) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        library: 'maplibre',
        context: ErrorDescription('while transforming the request for $url'),
      ),
    );
  }
}

var _listensToMode = false;

/// The network mode of the C library as this isolate last saw or set it, or
/// null before the isolate first used the library.
bool? _offline;

/// Sets [MapLibreNetwork.offline] as the network mode of the C library,
/// which applies to every runtime of the process: offline, or automatic,
/// where the library follows whether the device has a network.
///
/// The mode outlives the isolate: another engine, or this one before a hot
/// restart, may have set it. So the first call reads it, and if the process
/// is offline, sets [MapLibreNetwork.offline] to match. Later calls set only
/// changes.
void _applyNetworkMode() {
  if (_offline == null) {
    final offline = getNetworkState().mode == NetworkMode.offline;
    _offline = offline;
    if (offline && !MapLibreNetwork.offline) {
      // The first call comes before the listener, so this sets nothing.
      MapLibreNetwork.offline = true;
      return;
    }
  }
  final offline = MapLibreNetwork.offline;
  if (offline == _offline) return;
  setNetworkMode(offline ? NetworkMode.offline : NetworkMode.automatic);
  _offline = offline;
}
