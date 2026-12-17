import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre/src/marker_cluster.dart';

void main() {
  group('clusterOffsets', () {
    List<List<int>> cluster(
      List<Offset?> offsets, {
      double radius = 10,
      int minPoints = 2,
    }) => clusterOffsets(offsets, radius: radius, minPoints: minPoints);

    test('keeps points apart from each other on their own', () {
      expect(cluster(const [Offset.zero, Offset(20, 0), Offset(0, 20)]), [
        [0],
        [1],
        [2],
      ]);
    });

    test('groups the points within the radius of the first', () {
      expect(
        cluster(const [
          Offset.zero,
          Offset(30, 0),
          Offset(6, 8), // 10 from the first
          Offset(-7, 0),
        ]),
        [
          [0, 2, 3],
          [1],
        ],
      );
    });

    test('measures from the first point, not the chain', () {
      // The third is within the radius of the second, not of the first.
      expect(cluster(const [Offset.zero, Offset(9, 0), Offset(18, 0)]), [
        [0, 1],
        [2],
      ]);
    });

    test('finds points across the cells of the grid', () {
      // On either side of a cell border, and in negative cells.
      expect(cluster(const [Offset(-0.5, -0.5), Offset(0.5, 0.5)]), [
        [0, 1],
      ]);
      expect(cluster(const [Offset(9.5, 9.5), Offset(10.5, 10.5)]), [
        [0, 1],
      ]);
    });

    test('leaves points on their own below minPoints', () {
      final offsets = [Offset.zero, const Offset(1, 0)];
      expect(cluster(offsets, minPoints: 3), [
        [0],
        [1],
      ]);
      expect(cluster([...offsets, const Offset(0, 1)], minPoints: 3), [
        [0, 1, 2],
      ]);
    });

    test('lets a later point take the points that the first left', () {
      // The first has one neighbour, too few; the second takes it along
      // with its own.
      expect(
        cluster(const [
          Offset.zero,
          Offset(8, 0),
          Offset(16, 0),
          Offset(17, 0),
        ], minPoints: 3),
        [
          [0],
          [1, 2, 3],
        ],
      );
    });

    test('leaves out the points without an offset', () {
      expect(
        cluster(const [Offset.zero, null, Offset(1, 0), Offset(double.nan, 0)]),
        [
          [0, 2],
        ],
      );
    });

    test('groups many points like a pairwise search', () {
      // A deterministic scatter, against the plain quadratic search.
      final offsets = [
        for (var i = 0; i < 400; i++)
          Offset((i * 37 % 211).toDouble(), (i * 53 % 197).toDouble()),
      ];
      const radius = 15.0;
      final expected = <List<int>>[];
      final grouped = List.filled(offsets.length, false);
      for (var i = 0; i < offsets.length; i++) {
        if (grouped[i]) continue;
        final group = [
          i,
          for (var j = i + 1; j < offsets.length; j++)
            if (!grouped[j] && (offsets[j] - offsets[i]).distance <= radius) j,
        ];
        if (group.length < 2) {
          grouped[i] = true;
          expected.add([i]);
          continue;
        }
        for (final j in group) {
          grouped[j] = true;
        }
        expected.add(group);
      }
      expect(cluster(offsets, radius: radius), expected);
    });
  });

  group('MarkerCluster', () {
    Marker at(double lon, double lat) => Marker(
      point: Geographic(lon: lon, lat: lat),
      size: const Size.square(10),
      child: const SizedBox(),
    );

    test('has the center, bounds and count of its markers', () {
      final markers = [at(0, 0), at(4, 2), at(2, -2)];
      final cluster = MarkerCluster(markers);
      expect(cluster.count, 3);
      expect(cluster.point, const Geographic(lon: 2, lat: 0));
      expect(
        cluster.bounds,
        const GeoBox(west: 0, south: -2, east: 4, north: 2),
      );
      expect(cluster, MarkerCluster(List.of(markers)));
      expect(cluster.hashCode, MarkerCluster(List.of(markers)).hashCode);
      expect(cluster, isNot(MarkerCluster(markers.sublist(1))));
    });

    test('spans the antimeridian between markers on both sides of it', () {
      final cluster = MarkerCluster([
        at(179.9, 1),
        at(-179.9, -1),
        at(179.5, 0),
      ]);
      expect(cluster.point.lon, closeTo(539.5 / 3, 1e-9));
      expect(cluster.point.lat, closeTo(0, 1e-9));
      final bounds = cluster.bounds;
      expect(bounds.spansAntimeridian, isTrue);
      expect(bounds.west, closeTo(179.5, 1e-9));
      expect(bounds.east, closeTo(-179.9, 1e-9));
      expect(bounds.width, closeTo(0.6, 1e-9));
    });

    test('wraps a center beyond the antimeridian', () {
      final cluster = MarkerCluster([at(-179.9, 0), at(179.7, 0)]);
      expect(cluster.point.lon, closeTo(179.9, 1e-9));
      expect(cluster.bounds.spansAntimeridian, isTrue);
    });
  });
}
