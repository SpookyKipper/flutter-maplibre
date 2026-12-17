import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:maplibre_platform_interface/maplibre_platform_interface.dart';

/// The kind of resource that a map requests.
///
/// {@category Network}
enum MapResourceKind {
  /// A resource of no other kind.
  unknown,

  /// A style JSON.
  style,

  /// The TileJSON of a source.
  source,

  /// A tile.
  tile,

  /// A glyph range of a font.
  glyphs,

  /// The image of a sprite.
  spriteImage,

  /// The JSON index of a sprite.
  spriteJson,

  /// An image, such as the one of an image source.
  image,
}

/// Changes a request before a map sends it: the URL to load instead, and
/// headers to send with it. Return null to send the request as it is.
///
/// Runs for every request of every map and of the [OfflineManager], and the
/// request waits for it, so answer quickly. It may be asynchronous, for
/// example to refresh an access token.
///
/// {@category Network}
typedef RequestTransform = FutureOr<RequestChange?> Function(
  String url,
  MapResourceKind kind,
);

/// What a [RequestTransform] changes about a request.
///
/// {@category Network}
@immutable
class RequestChange {
  /// Loads [url] instead of the request's URL, if given, and sends
  /// [headers] with the request.
  const RequestChange({this.url, this.headers = const {}});

  /// The URL to load instead, or null to keep the request's URL.
  final String? url;

  /// The headers to send, by name.
  ///
  /// Header names ignore letter case. `User-Agent` and `Accept` replace the
  /// map's own, except on web, where the browser sets the user agent.
  /// Headers that the HTTP client manages, such as `Host` or `Range`, can't
  /// be set, and a redirect to another origin drops the headers. On web, the
  /// browser asks the server for permission (a CORS preflight) before a
  /// cross-origin request with custom headers, and a request with custom
  /// headers fails if the server redirects it.
  final Map<String, String> headers;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is RequestChange &&
          url == other.url &&
          mapEquals(headers, other.headers);

  @override
  int get hashCode => Object.hash(
    url,
    Object.hashAllUnordered(
      headers.entries.map((e) => Object.hash(e.key, e.value)),
    ),
  );

  @override
  String toString() => 'RequestChange(url: $url, headers: $headers)';
}

/// Serves the requests that match [ResourceProvider.routes] from Dart.
///
/// Return the resource, or [ResourceResponse.passThrough] to load the
/// request as usual. It may be asynchronous, for example to read a file or
/// a database, and the request waits for it.
///
/// {@category Network}
typedef ResourceProviderCallback = FutureOr<ResourceResponse> Function(
  ResourceRequest request,
);

/// Serves resources of maps and the [OfflineManager] from Dart instead of
/// the network, such as tiles from a database, the app bundle or a custom
/// URL scheme like `app://`.
///
/// ```dart
/// MapLibreNetwork.resourceProvider = ResourceProvider(
///   routes: const [ResourceRoute(urlPrefix: 'app://tiles/')],
///   callback: (request) async {
///     final tile = await database.readTile(request.url);
///     return tile == null ? const .notFound() : .bytes(tile);
///   },
/// );
/// ```
///
/// {@category Network}
@immutable
class ResourceProvider {
  /// Serves the requests that [routes] match with [callback].
  ResourceProvider({
    required this.callback,
    required List<ResourceRoute> routes,
  }) : routes = List.unmodifiable(routes);

  /// Answers each request that [routes] match.
  final ResourceProviderCallback callback;

  /// The requests that the provider serves. Requests that no route matches
  /// load as usual and never reach Dart, and without routes the provider
  /// serves none.
  ///
  /// `[ResourceRoute()]` serves every request. Each request of every map,
  /// such as each tile, then waits for Dart, so prefer routes that match
  /// only the requests that the provider serves.
  final List<ResourceRoute> routes;
}

/// The requests that a [ResourceProvider] serves: the ones whose URL starts
/// with [urlPrefix] and whose kind is one of [kinds].
///
/// {@category Network}
@immutable
class ResourceRoute {
  /// Matches the requests of [kinds] whose URL starts with [urlPrefix].
  const ResourceRoute({this.urlPrefix = '', this.kinds = const {}});

  /// The start of the URLs that the route covers, such as `app://` or
  /// `https://tiles.example.com/`. It matches the exact characters, before
  /// any [MapLibreNetwork.requestTransform]. Empty covers every URL.
  final String urlPrefix;

  /// The kinds of resource that the route covers. Empty covers every kind.
  final Set<MapResourceKind> kinds;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceRoute &&
          urlPrefix == other.urlPrefix &&
          setEquals(kinds, other.kinds);

  @override
  int get hashCode => Object.hash(urlPrefix, Object.hashAllUnordered(kinds));

  @override
  String toString() => 'ResourceRoute(urlPrefix: $urlPrefix, kinds: $kinds)';
}

/// The bytes from [start] to [end] of a resource, both included, that a
/// [ResourceRequest] asks for.
///
/// {@category Network}
@immutable
class ResourceRange {
  /// The bytes from [start] to [end], both included.
  const ResourceRange({required this.start, required this.end});

  /// The offset of the first byte.
  final int start;

  /// The offset of the last byte.
  final int end;

  /// The number of bytes from [start] to [end].
  int get length => end - start + 1;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceRange && start == other.start && end == other.end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'ResourceRange($start-$end)';
}

/// A request that a [ResourceProvider] serves.
///
/// {@category Network}
class ResourceRequest {
  /// Creates a request for [url] of [kind]. Its [isCancelled] calls
  /// `isCancelled`, and its [cancelled] completes with the future that
  /// `whenCancelled` returns, which it asks for once, the first time.
  ResourceRequest({
    required this.url,
    required this.kind,
    this.range,
    this._isCancelled,
    this._whenCancelled,
  });

  /// The URL that the style, the source or the [OfflineManager] asks for,
  /// before any [MapLibreNetwork.requestTransform].
  final String url;

  /// What the map loads.
  final MapResourceKind kind;

  /// The only bytes of the resource that the request wants, or null for
  /// the whole resource. A ranged request expects
  /// [ResourceResponse.bytes] with exactly these bytes, such as the
  /// requests of a `pmtiles://` source for parts of the archive.
  final ResourceRange? range;

  final bool Function()? _isCancelled;
  final Future<void> Function()? _whenCancelled;

  /// Whether the map no longer needs the resource, such as a tile that left
  /// the view. The answer to a cancelled request is dropped, so a provider
  /// can check this to skip slow work.
  bool get isCancelled => _isCancelled?.call() ?? false;

  /// Completes once the map no longer needs the resource, such as a tile
  /// that left the view, so that a provider can stop slow work, like an
  /// HTTP request. It never completes for a request that isn't cancelled.
  late final Future<void> cancelled =
      _whenCancelled?.call() ?? Completer<void>().future;

  @override
  String toString() =>
      'ResourceRequest(url: $url, kind: $kind'
      '${range == null ? '' : ', range: $range'})';
}

/// The answer of a [ResourceProvider] to a request.
///
/// {@category Network}
@immutable
sealed class ResourceResponse {
  const ResourceResponse._();

  /// The resource is [data]. For a request with a [ResourceRequest.range],
  /// [data] holds only the bytes of the range.
  const factory ResourceResponse.bytes(Uint8List data) = ResourceResponseBytes;

  /// The resource exists and is empty, such as a tile without data.
  const factory ResourceResponse.noContent() = ResourceResponseNoContent;

  /// The resource doesn't exist.
  const factory ResourceResponse.notFound() = ResourceResponseNotFound;

  /// Loading the resource failed with [message].
  const factory ResourceResponse.error(String message) = ResourceResponseError;

  /// Loads the request as usual, as if no route matched it.
  const factory ResourceResponse.passThrough() = ResourceResponsePassThrough;
}

/// The resource of a request, see [ResourceResponse.bytes].
///
/// {@category Network}
final class ResourceResponseBytes extends ResourceResponse {
  /// Answers with [data].
  const ResourceResponseBytes(this.data) : super._();

  /// The bytes of the resource.
  final Uint8List data;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ResourceResponseBytes && listEquals(data, other.data);

  @override
  int get hashCode => Object.hashAll(data);

  @override
  String toString() => 'ResourceResponse.bytes(${data.length} bytes)';
}

/// An empty resource, see [ResourceResponse.noContent].
///
/// {@category Network}
final class ResourceResponseNoContent extends ResourceResponse {
  /// Answers with an empty resource.
  const ResourceResponseNoContent() : super._();

  @override
  bool operator ==(Object other) => other is ResourceResponseNoContent;

  @override
  int get hashCode => (ResourceResponseNoContent).hashCode;

  @override
  String toString() => 'ResourceResponse.noContent()';
}

/// A missing resource, see [ResourceResponse.notFound].
///
/// {@category Network}
final class ResourceResponseNotFound extends ResourceResponse {
  /// Answers that the resource doesn't exist.
  const ResourceResponseNotFound() : super._();

  @override
  bool operator ==(Object other) => other is ResourceResponseNotFound;

  @override
  int get hashCode => (ResourceResponseNotFound).hashCode;

  @override
  String toString() => 'ResourceResponse.notFound()';
}

/// A failed request, see [ResourceResponse.error].
///
/// {@category Network}
final class ResourceResponseError extends ResourceResponse {
  /// Fails the request with [message].
  const ResourceResponseError(this.message) : super._();

  /// What went wrong.
  final String message;

  @override
  bool operator ==(Object other) =>
      other is ResourceResponseError && message == other.message;

  @override
  int get hashCode => message.hashCode;

  @override
  String toString() => 'ResourceResponse.error($message)';
}

/// A request that loads as usual, see [ResourceResponse.passThrough].
///
/// {@category Network}
final class ResourceResponsePassThrough extends ResourceResponse {
  /// Loads the request as usual.
  const ResourceResponsePassThrough() : super._();

  @override
  bool operator ==(Object other) => other is ResourceResponsePassThrough;

  @override
  int get hashCode => (ResourceResponsePassThrough).hashCode;

  @override
  String toString() => 'ResourceResponse.passThrough()';
}

/// How every map and the [OfflineManager] request their resources.
///
/// The settings apply to every map, the ones that exist and the ones created
/// later, and to the downloads of the [OfflineManager]:
///
/// ```dart
/// MapLibreNetwork.requestTransform = (url, kind) {
///   if (!url.startsWith('https://tiles.example.com/')) return null;
///   return RequestChange(headers: {'Authorization': 'Bearer $token'});
/// };
/// ```
///
/// {@category Network}
abstract final class MapLibreNetwork {
  static RequestTransform? _requestTransform;
  static ResourceProvider? _resourceProvider;
  static var _offline = false;
  static final _changes = _Changes();

  /// Changes the URL and headers of every request, or null to send every
  /// request as it is. Defaults to null.
  ///
  /// An error that it throws is reported to [FlutterError.onError], and the
  /// request goes out as it is.
  static RequestTransform? get requestTransform => _requestTransform;

  static set requestTransform(RequestTransform? value) {
    if (value == _requestTransform) return;
    _requestTransform = value;
    _changes.notify();
  }

  /// Serves the requests that its routes match from Dart, or null to load
  /// every request as usual. Defaults to null.
  ///
  /// It sees each request before [requestTransform], which changes only the
  /// requests that it passes through. An error that its callback throws is
  /// reported to [FlutterError.onError], and the request fails.
  static ResourceProvider? get resourceProvider => _resourceProvider;

  static set resourceProvider(ResourceProvider? value) {
    if (value == _resourceProvider) return;
    _resourceProvider = value;
    _changes.notify();
  }

  /// Whether maps and the [OfflineManager] use only the cache and the
  /// offline regions, and request nothing from the network. Defaults to
  /// false, where they use the network while the device has one.
  ///
  /// While offline, maps show the resources that are cached or in an
  /// offline region. Requests for the others, and offline region
  /// downloads, wait and start once [offline] is false again. Use it for an
  /// "offline only" setting that guarantees that maps use no mobile data,
  /// or to test offline regions without turning off the device network.
  ///
  /// The setting applies to the whole app process, also to the maps of
  /// other Flutter engines, and it outlives a hot restart. When the first
  /// map or [OfflineManager] of an engine starts while the process is
  /// offline, [offline] turns true to match.
  static bool get offline => _offline;

  static set offline(bool value) {
    if (value == _offline) return;
    _offline = value;
    _changes.notify();
  }

  /// Notifies the platform implementations when a setting changes.
  static Listenable get changes => _changes;

  /// What [requestTransform] changes about a request for [url] of [kind], or
  /// null if it is null, keeps the request or fails.
  static Future<RequestChange?> transformRequest(
    String url,
    MapResourceKind kind,
  ) async {
    final transform = _requestTransform;
    if (transform == null) return null;
    try {
      return await transform(url, kind);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'maplibre',
          context: ErrorDescription('while transforming the request for $url'),
        ),
      );
      return null;
    }
  }

  /// What [provider] answers to [request], an error if it throws.
  static Future<ResourceResponse> provideResource(
    ResourceProvider provider,
    ResourceRequest request,
  ) async {
    try {
      return await provider.callback(request);
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'maplibre',
          context: ErrorDescription('while providing ${request.url}'),
        ),
      );
      return ResourceResponse.error('$error');
    }
  }

  /// Restores the defaults: no request transform, no resource provider and
  /// online.
  static void reset() {
    requestTransform = null;
    resourceProvider = null;
    offline = false;
  }
}

class _Changes extends ChangeNotifier {
  void notify() => notifyListeners();
}
