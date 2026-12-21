---
title: 'GeoJSON'
description: 'Add points, lines and polygons from GeoJSON, and cluster points.'
icon: lucide/braces
---

# GeoJSON Source

You can use
the [GeoJsonSource](https://pub.dev/documentation/maplibre/latest/maplibre/GeoJsonSource-class.html)
to attach data like points, lines or polygons, from a GeoJSON file with
`GeoJsonSource.url` or from `GeoJsonData` with `GeoJsonSource.data`. The data can then be used in a
[CircleStyleLayer](../style-layers/index.md#circle),
[FillStyleLayer](../style-layers/index.md#fill),
[HeatmapStyleLayer](../style-layers/index.md#heatmap),
[LineStyleLayer](../style-layers/index.md#line) or
[SymbolStyleLayer](../style-layers/index.md#symbol).

<iframe class="ml-demo" src="../../../demo/#/sources/geojson?embedded=true" title="The GeoJSON source example of the demo" loading="lazy" allow="fullscreen"></iframe>

`GeoJsonData` takes geobase objects, or GeoJSON that you already have as text
or as decoded JSON. Both skip building geobase objects in Dart, which matters
for large data.

```dart
// geobase objects
await style.sources.add(
  GeoJsonSource.data(
    id: 'points',
    data: .featureCollection(
      FeatureCollection([
        Feature(geometry: Point(Geographic(lon: 9.17, lat: 47.68))),
      ]),
    ),
  ),
);

// GeoJSON text, such as a file or a response body
await style.sources.add(
  GeoJsonSource.data(id: 'routes', data: .text(response.body)),
);
```

## Clusters

A `GeoJsonCluster` groups nearby points into clusters. Cluster features have
the properties `cluster`, `cluster_id` and `point_count`, plus the cluster
properties you define:

```dart
await style.sources.add(
  GeoJsonSource.url(
    id: 'earthquakes',
    url: 'https://example.com/earthquakes.geojson',
    cluster: GeoJsonCluster(
      radius: 50,
      properties: {
        'sum': ClusterProperty(
          reduce: .sum([
            Expression.accumulated().asNumber(),
            Expression.get('sum').asNumber(),
          ]),
          map: .get('mag'),
        ),
      },
    ),
  ),
);

final clusterId = feature.properties['cluster_id']! as int;
final zoom = await controller.getClusterExpansionZoom('earthquakes', clusterId);
final points = await controller.getClusterLeaves('earthquakes', clusterId, limit: 100);
final children = await controller.getClusterChildren('earthquakes', clusterId);
```

## Update the data

Replace the data of a GeoJSON source without removing its layers:

```dart
await style.sources.updateGeoJsonData('points', .text(geoJsonString));
await style.sources.updateGeoJsonUrl('points', 'https://example.com/data.geojson');
```

Large updates don't block the UI thread, as the map prepares the data in the
background. A small source that changes often, such as a feature the user
drags, can set `synchronousTiling: true`: the map then shows each update in
the next frame.

## Filter and ids

`filter` keeps only the features for which an expression is true, before the
map cuts the data into tiles. `promoteId` makes a property the id of each
feature, and `generateId` numbers features without ids, which the
[feature state](../style-layers/feature-state.md) needs:

```dart
GeoJsonSource.data(
  id: 'shops',
  data: data,
  filter: .equal(.get('open'), const .literal(true)),
  promoteId: 'shopId',
)
```
