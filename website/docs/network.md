---
icon: lucide/globe
description: 'Serve resources from Dart, change request headers and URLs, and switch maps offline.'
---

# Network

`MapLibreNetwork` holds static settings for how maps load their styles,
tiles, glyphs, sprites and images. They apply to every map, the ones that
exist and the ones created later, and to the downloads of the
[`OfflineManager`](offline.md). A change reaches the requests that follow it;
resources that are already loaded or cached stay as they are.

## Request transform

`requestTransform` changes the requests before they are sent: it can load
another URL, for example with a key as a query parameter, and add HTTP
headers, for example an API key for your own tile server:

```dart
MapLibreNetwork.requestTransform = (url, kind) {
  if (!url.startsWith('https://tiles.example.com/')) return null;
  return RequestChange(
    url: kind == MapResourceKind.tile ? '$url?key=$apiKey' : null,
    headers: {'Authorization': 'Bearer $token'},
  );
};
```

Return null to send a request as it is, and leave `url` null to keep its
URL. The transform may be asynchronous, for example to refresh an access
token, but every request waits for it, so answer quickly. If it throws, the
error goes to `FlutterError.onError` and the request goes out as it is.

A `User-Agent` or `Accept` header replaces the map's own, except that on
web the browser sets the user agent. Headers that the HTTP client manages,
such as `Host` or `Range`, can't be set. On web, a cross-origin request with
custom headers needs the server to allow them (a CORS preflight).

For example, [Martin](https://maplibre.org/martin/) serves MapLibre Tiles
(MLT) only to requests that accept them, and MVT to the others. Give the
`"encoding": "mlt"` source tile URLs of their own, such as with `?mlt=1`, and
ask for MLT there:

```dart
MapLibreNetwork.requestTransform = (url, kind) {
  if (kind != MapResourceKind.tile || !url.endsWith('mlt=1')) return null;
  return const RequestChange(
    headers: {'Accept': 'application/vnd.maplibre-tile'},
  );
};
```

Tiles from the cache don't pass the transform, so a tile cached as MVT under
the same URL would stay MVT: that is why the MLT tiles need their own URLs.

## Resource provider

`resourceProvider` serves requests from Dart instead of the network, for
example tiles from a database or the app bundle, decrypted or generated
tiles, or a style and its glyphs and sprites that ship with the app. Its
routes say which requests it serves: the ones whose URL starts with a
prefix, optionally only of some kinds. Requests that no route matches load
as usual and never wait for Dart. `[ResourceRoute()]` serves every request,
but then each tile of every map waits for Dart.

```dart
MapLibreNetwork.resourceProvider = ResourceProvider(
  routes: const [
    ResourceRoute(urlPrefix: 'app://tiles/', kinds: {MapResourceKind.tile}),
  ],
  callback: (request) async {
    final tile = await database.readTile(request.url);
    return tile == null ? const .notFound() : .bytes(tile);
  },
);
```

A route may use a URL scheme of your own, such as `app://`, so a style can
name `app://tiles/{z}/{x}/{y}.pbf` as the tiles of a source, `app://fonts/…`
as its glyphs and `app://sprite` as its sprite, on every platform. The
callback answers with one of:

| Answer                  | Meaning                                                        |
|-------------------------|----------------------------------------------------------------|
| `.bytes(data)`          | The resource.                                                  |
| `.noContent()`          | The resource exists and is empty, such as a tile without data. |
| `.notFound()`           | The resource doesn't exist.                                    |
| `.error(message)`       | Loading failed. The map logs the message.                      |
| `.passThrough()`        | Load the request as usual, as if no route matched it.          |

The callback may be asynchronous, and the request waits for it. A map asks
it each time it loads a resource, without caching the answer, and an
[offline region](offline.md) download keeps what it answers, so the region
loads without the provider. If the map no longer needs a resource, such as a
tile that left the view, its answer is dropped: check `request.isCancelled`,
or wait for `request.cancelled`, to stop slow work. If the callback throws,
the error goes to `FlutterError.onError` and the request fails.

A request with a `range`, such as one of a `pmtiles://` source for a part of
the archive, wants only those bytes, from `range.start` to `range.end`,
both included. The range may reach past the end of the resource:

```dart
final range = request.range;
if (range == null) return .bytes(archive);
final end = math.min(range.end + 1, archive.length);
return .bytes(Uint8List.sublistView(archive, math.min(range.start, end), end));
```

The provider sees the URL as the style names it, before the request
transform, which changes only the requests that the provider passes through.
`file://` URLs load without the provider.

## Offline

`offline` keeps maps and the `OfflineManager` from using the network, for
example for an "offline only" setting that guarantees that maps use no
mobile data, or to test [offline regions](offline.md) without turning off
the device network:

```dart
MapLibreNetwork.offline = true;
```

While offline, maps show what is in the cache and in the offline regions.
Requests for other resources, and offline region downloads, wait and start
once `offline` is false again. The setting applies to the whole app process,
also to the maps of other Flutter engines, and outlives a hot restart: when
the first map or `OfflineManager` of an engine starts while the process is
offline, `offline` turns true to match.

`MapLibreNetwork.reset()` removes the transform and the provider and goes
online again.
