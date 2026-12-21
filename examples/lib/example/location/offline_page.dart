import 'dart:async';
import 'dart:math';

import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Offline maps as an app would offer them: frame an area, download it, and
/// open it later without the network.
@immutable
class OfflinePage extends StatefulWidget {
  const OfflinePage({super.key});

  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

/// How much detail a download keeps: its highest zoom level.
enum _Detail {
  overview('Overview', 11),
  streets('Streets', 14),
  buildings('Buildings', 16);

  const _Detail(this.label, this.maxZoom);

  final String label;
  final int maxZoom;
}

/// A downloaded region or one that is downloading, as the list shows it.
class _Region {
  _Region({
    required this.name,
    required this.definition,
    this.region,
    this.bytes = 0,
    this.progress,
    this.complete = false,
  });

  String name;
  final OfflineRegionDefinition definition;
  OfflineRegion? region;
  int bytes;
  double? progress;
  bool complete;
  StreamSubscription<DownloadProgress>? download;

  /// Counts the downloads, so that the end of a stopped one is ignored.
  int downloads = 0;

  /// Whether the region is downloading now. A region that isn't complete and
  /// doesn't download is paused: it stopped when the page closed, or failed.
  bool get downloading => download != null;

  /// Stops the download, if any.
  Future<void> cancel() async {
    final cancelled = download?.cancel();
    download = null;
    await cancelled;
  }
}

class _OfflinePageState extends State<OfflinePage> {
  final Future<OfflineManager> _manager = OfflineManager.createInstance();
  final _regions = <_Region>[];
  MapController? _controller;
  _Detail _detail = .streets;

  /// The tiles that the framed area needs, updated as the camera moves.
  int _tiles = 0;

  /// The size of the map, for the corners of the frame.
  Size? _mapSize;

  /// The space between the edge of the map and the frame of the download.
  static const _inset = 40.0;

  /// Whether maps were offline before the page opened. The offline mode
  /// applies to the whole app, so the page restores it when it closes.
  late final bool _wasOffline;

  @override
  void initState() {
    super.initState();
    _wasOffline = MapLibreNetwork.offline;
    unawaited(_load());
  }

  @override
  void dispose() {
    MapLibreNetwork.offline = _wasOffline;
    for (final region in _regions) {
      unawaited(region.cancel());
    }
    unawaited(_manager.then((manager) => manager.dispose()));
    super.dispose();
  }

  /// Lists the regions in the database, with their size.
  Future<void> _load() async {
    final manager = await _manager;
    final regions = await manager.listOfflineRegions();
    for (final region in regions) {
      final status = await manager.getRegionStatus(regionId: region.id);
      _regions.add(
        _Region(
          name: region.metadata['name'] as String? ?? 'Region ${region.id}',
          definition: region.definition,
          region: region,
          bytes: status.completedResourceSize,
          progress: status.progress,
          complete: status.complete,
        ),
      );
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'Move the map to frame an area and download it. The offline manager '
        'saves its tiles, the style, the glyphs and the sprites into the '
        'database of the map. Open a region to see it in offline mode, where '
        'maps load nothing from the network. Not on web.',
      ),
      options: [
        OptionSwitch(
          label: 'Offline mode',
          subtitle:
              'Every map of the app uses only the cache and the downloaded '
              'regions, until this page closes',
          value: MapLibreNetwork.offline,
          onChanged: (value) => setState(() => MapLibreNetwork.offline = value),
        ),
        const OptionHeading('Storage'),
        OptionButtons(
          children: [
            _storageButton(
              'Clear the cache',
              (manager) => manager.clearAmbientCache(),
            ),
            _storageButton(
              'Invalidate the cache',
              (manager) => manager.invalidateAmbientCache(),
            ),
            _storageButton('Pack the database', (manager) async {
              await manager.packDatabase();
            }),
            _storageButton('Delete everything', (manager) async {
              await manager.resetDatabase();
              if (mounted) setState(_regions.clear);
            }),
          ],
        ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth > 720;
          final picker = _picker(context);
          final list = _list(context);
          return wide
              ? Row(
                  children: [
                    Expanded(child: picker),
                    const VerticalDivider(width: 1),
                    SizedBox(width: 340, child: list),
                  ],
                )
              : Column(
                  children: [
                    Expanded(child: picker),
                    const Divider(height: 1),
                    SizedBox(height: 260, child: list),
                  ],
                );
        },
      ),
    );
  }

  /// The map to frame an area on, and the bar to download it.
  Widget _picker(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              _mapSize = constraints.biggest;
              return Stack(
                children: [
                  MapLibreMap(
                    options: const MapOptions(
                      style: ExampleData.liberty,
                      // North up and flat, so that the frame is the box of
                      // the download.
                      movements: MapMovements(rotate: false, pitch: false),
                      // Porto and the mouth of the Douro.
                      initCamera: CameraUpdate.position(
                        center: Geographic(lon: -8.62, lat: 41.15),
                        zoom: 12.5,
                      ),
                    ),
                    onMapCreated: (controller) => _controller = controller,
                    onCameraMoveEnd: (_) => _estimate(),
                    onStyleLoaded: (_) => _estimate(),
                    children: const [SourceAttribution(), MapScalebar()],
                  ),
                  // Dims the map outside of the frame.
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(painter: _FramePainter(_inset)),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Material(
          color: theme.colorScheme.surfaceContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Wrap(
              spacing: 12,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SegmentedButton<_Detail>(
                  segments: [
                    for (final detail in _Detail.values)
                      ButtonSegment(value: detail, label: Text(detail.label)),
                  ],
                  selected: {_detail},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) {
                    setState(() => _detail = value.single);
                    _estimate();
                  },
                ),
                Text(
                  _tiles == 0
                      ? 'Frame an area'
                      : 'About ${_megabytes(_tiles * _bytesPerTile)}',
                  style: theme.textTheme.bodyMedium,
                ),
                FilledButton.icon(
                  onPressed: _tiles == 0 ? null : _download,
                  icon: const Icon(Icons.download),
                  label: const Text('Download'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The downloaded regions.
  Widget _list(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text('Offline maps', style: theme.textTheme.titleMedium),
        ),
        if (_regions.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              'Download an area to use it without the network.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final region in _regions) _tile(region),
      ],
    );
  }

  Widget _tile(_Region region) {
    final percent = ((region.progress ?? 0) * 100).round();
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Brand.lightBlue,
        foregroundColor: Brand.blue,
        child: region.complete
            ? const Icon(Icons.offline_pin)
            : region.downloading
            ? Padding(
                padding: const EdgeInsets.all(8),
                child: CircularProgressIndicator(
                  value: region.progress,
                  strokeWidth: 3,
                ),
              )
            : const Icon(Icons.pause),
      ),
      title: Text(region.name),
      subtitle: Text(
        region.complete
            ? '${_megabytes(region.bytes)} · '
                  'zoom ${region.definition.minZoom.round()} to '
                  '${region.definition.maxZoom.round()}'
            : region.downloading
            ? 'Downloading, $percent %'
            : 'Paused, $percent %',
      ),
      onTap: region.complete ? () => _open(region) : null,
      trailing: PopupMenuButton<String>(
        onSelected: (action) => switch (action) {
          'open' => _open(region),
          'update' => _update(region),
          'resume' => _resume(region),
          _ => _delete(region),
        },
        itemBuilder: (context) => [
          if (region.complete) ...[
            const PopupMenuItem(value: 'open', child: Text('Open offline')),
            const PopupMenuItem(value: 'update', child: Text('Update')),
          ] else if (!region.downloading)
            const PopupMenuItem(value: 'resume', child: Text('Resume')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ),
    );
  }

  /// The average size of a tile of the style, for the estimate.
  static const int _bytesPerTile = 40 * 1024;

  /// Counts the tiles of the frame from zoom 0 to the zoom of [_detail].
  void _estimate() {
    final bounds = _frameBounds();
    if (bounds == null) return;
    var tiles = 0;
    for (var zoom = 0; zoom <= _detail.maxZoom; zoom++) {
      final n = 1 << zoom;
      int x(double lon) => ((lon + 180) / 360 * n).floor().clamp(0, n - 1);
      int y(double lat) {
        final rad = lat * pi / 180;
        final value = (1 - log(tan(rad) + 1 / cos(rad)) / pi) / 2 * n;
        return value.floor().clamp(0, n - 1);
      }

      tiles +=
          (x(bounds.east) - x(bounds.west) + 1) *
          (y(bounds.south) - y(bounds.north) + 1);
    }
    if (mounted) setState(() => _tiles = tiles);
  }

  /// The area inside the frame.
  GeoBox? _frameBounds() {
    final controller = _controller;
    final size = _mapSize;
    if (controller == null || size == null) return null;
    final [topLeft, bottomRight] = controller.toLngLats([
      const Offset(_inset, _inset),
      Offset(size.width - _inset, size.height - _inset),
    ]);
    return GeoBox(
      west: topLeft.lon,
      north: topLeft.lat,
      east: bottomRight.lon,
      south: bottomRight.lat,
    );
  }

  Future<void> _download() async {
    final bounds = _frameBounds();
    if (bounds == null) return;
    final name = await _askName('Area ${_regions.length + 1}');
    if (name == null || !mounted) return;
    final region = _Region(
      name: name,
      definition: OfflineTilePyramidRegionDefinition(
        bounds: bounds,
        styleUrl: ExampleData.libertyUrl,
        minZoom: 0,
        maxZoom: _detail.maxZoom.toDouble(),
        pixelRatio: MediaQuery.devicePixelRatioOf(context),
      ),
      progress: 0,
    );
    setState(() => _regions.insert(0, region));
    final manager = await _manager;
    _listen(
      region,
      manager.downloadRegion(
        definition: region.definition,
        metadata: {'name': name},
      ),
    );
  }

  /// Downloads what changed since the last download.
  Future<void> _update(_Region region) async {
    final id = region.region?.id;
    if (id == null) return;
    final manager = await _manager;
    await manager.invalidateRegion(regionId: id);
    setState(() {
      region
        ..complete = false
        ..progress = 0;
    });
    _listen(region, manager.resumeDownload(regionId: id));
  }

  /// Continues a paused download.
  Future<void> _resume(_Region region) async {
    final id = region.region?.id;
    if (id == null) return;
    final manager = await _manager;
    _listen(region, manager.resumeDownload(regionId: id));
  }

  void _listen(_Region region, Stream<DownloadProgress> stream) {
    unawaited(region.cancel());
    final run = ++region.downloads;
    void stopped() {
      if (region.downloads != run) return;
      region.download = null;
      if (mounted) setState(() {});
    }

    region.download = stream.listen(
      (update) {
        if (!mounted) return;
        setState(() {
          region
            ..region = update.region
            ..progress = update.progress ?? region.progress
            ..bytes = update.status.completedResourceSize
            ..complete = update.downloadCompleted;
        });
      },
      onError: (Object error) {
        stopped();
        _message('The download failed: $error');
      },
      onDone: stopped,
    );
    if (mounted) {
      setState(() {});
    } else {
      unawaited(region.cancel());
    }
  }

  Future<void> _delete(_Region region) async {
    await region.cancel();
    final id = region.region?.id;
    if (id != null) await (await _manager).deleteRegion(regionId: id);
    if (mounted) setState(() => _regions.remove(region));
  }

  Future<void> _open(_Region region) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) =>
            _OfflineMapPage(name: region.name, definition: region.definition),
      ),
    );
    // The region page restores the offline mode: show it in the switch.
    if (mounted) setState(() {});
  }

  Future<String?> _askName(String suggestion) {
    final text = TextEditingController(text: suggestion);
    return showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Name this offline map'),
        content: TextField(
          controller: text,
          autofocus: true,
          onSubmitted: (value) => Navigator.pop(context, value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, text.text),
            child: const Text('Download'),
          ),
        ],
      ),
    ).whenComplete(text.dispose);
  }

  Widget _storageButton(
    String label,
    Future<void> Function(OfflineManager manager) action,
  ) => OutlinedButton(
    onPressed: () async {
      try {
        await action(await _manager);
        _message('$label: done');
      } on Exception catch (error) {
        _message('$label failed: $error');
      }
    },
    child: Text(label),
  );

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _megabytes(int bytes) =>
      '${(bytes / (1024 * 1024)).toStringAsFixed(bytes < 10 << 20 ? 1 : 0)} MB';
}

/// A downloaded region, shown in offline mode while the page is open.
class _OfflineMapPage extends StatefulWidget {
  const _OfflineMapPage({required this.name, required this.definition});

  final String name;
  final OfflineRegionDefinition definition;

  @override
  State<_OfflineMapPage> createState() => _OfflineMapPageState();
}

class _OfflineMapPageState extends State<_OfflineMapPage> {
  /// Whether maps were offline before the page opened.
  late final bool _wasOffline;

  @override
  void initState() {
    super.initState();
    _wasOffline = MapLibreNetwork.offline;
    // Offline like an app without a connection: only the downloaded region
    // and the cache show.
    MapLibreNetwork.offline = true;
  }

  @override
  void dispose() {
    MapLibreNetwork.offline = _wasOffline;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bounds = widget.definition.bounds;
    final offline = MapLibreNetwork.offline;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.name),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilterChip(
              avatar: Icon(offline ? Icons.cloud_off : Icons.cloud_done),
              label: Text(offline ? 'Offline' : 'Online'),
              selected: offline,
              onSelected: (value) =>
                  setState(() => MapLibreNetwork.offline = value),
            ),
          ),
        ],
      ),
      body: MapLibreMap(
        options: MapOptions(
          style: MapStyle.url(widget.definition.styleUrl),
          initCamera: CameraUpdate.bounds(
            bounds,
            margin: const EdgeInsets.all(32),
          ),
        ),
        layers: [
          PolylineLayer(
            color: const .literal(Brand.blue),
            width: const .literal(2),
            dashArray: const .literal([2, 2]),
            polylines: [
              Feature(
                geometry: LineString.from([
                  Geographic(lon: bounds.west, lat: bounds.south),
                  Geographic(lon: bounds.west, lat: bounds.north),
                  Geographic(lon: bounds.east, lat: bounds.north),
                  Geographic(lon: bounds.east, lat: bounds.south),
                  Geographic(lon: bounds.west, lat: bounds.south),
                ]),
              ),
            ],
          ),
        ],
        children: const [SourceAttribution(), MapScalebar()],
      ),
    );
  }
}

/// Dims everything but a frame [inset] from the edges.
class _FramePainter extends CustomPainter {
  const _FramePainter(this.inset);

  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      Rect.fromLTRB(inset, inset, size.width - inset, size.height - inset),
      const Radius.circular(12),
    );
    canvas
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRect(Offset.zero & size),
          Path()..addRRect(frame),
        ),
        Paint()..color = const Color(0x66111725),
      )
      ..drawRRect(
        frame,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = const Color(0xFFFFFFFF),
      );
  }

  @override
  bool shouldRepaint(_FramePainter oldDelegate) => inset != oldDelegate.inset;
}
