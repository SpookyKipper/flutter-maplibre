import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// Takes an image of the map, shows a preview and saves it.
@immutable
class SnapshotPage extends StatefulWidget {
  const SnapshotPage({super.key});

  @override
  State<SnapshotPage> createState() => _SnapshotPageState();
}

class _SnapshotPageState extends State<SnapshotPage> {
  MapController? _controller;
  Uint8List? _image;
  var _pixelRatio = 1.0;
  var _busy = false;
  String? _status;

  @override
  Widget build(BuildContext context) {
    final image = _image;
    return ExampleScaffold(
      info: const Text(
        'takeSnapshot returns the map as a PNG image, without the widgets '
        'drawn over it. The pixel ratio sets its resolution.',
      ),
      options: [
        OptionSlider(
          label: 'Pixel ratio',
          value: _pixelRatio,
          min: 0.5,
          max: 3,
          divisions: 5,
          format: (value) => '${value}x',
          onChanged: (value) => setState(() => _pixelRatio = value),
        ),
        OptionButtons(
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _takeSnapshot,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Take snapshot'),
            ),
            OutlinedButton.icon(
              onPressed: image == null ? null : () => _save(image),
              icon: const Icon(Icons.download),
              label: const Text(kIsWeb ? 'Download' : 'Save'),
            ),
          ],
        ),
        if (image != null) ...[
          const OptionHeading('Preview'),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(image, gaplessPlayback: true),
          ),
        ],
        if (_status case final status?) OptionStatus(status),
      ],
      body: MapLibreMap(
        options: const MapOptions(
          style: ExampleData.liberty,
          initCamera: CameraUpdate.position(
            center: Geographic(lon: 18.108, lat: 42.641),
            zoom: 15,
            pitch: 45,
          ),
        ),
        onMapCreated: (controller) => _controller = controller,
        children: const [SourceAttribution()],
      ),
    );
  }

  Future<void> _takeSnapshot() async {
    final controller = _controller;
    if (controller == null) return;
    setState(() => _busy = true);
    try {
      final image = await controller.takeSnapshot(pixelRatio: _pixelRatio);
      if (!mounted) return;
      setState(() {
        _image = image;
        _status = image == null
            ? 'The map has not drawn yet.'
            : '${(image.lengthInBytes / 1024).round()} KB';
      });
    } on Object catch (error) {
      if (mounted) setState(() => _status = 'Snapshot failed: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(Uint8List image) async {
    try {
      // A save dialog on desktop, the share sheet or document picker on
      // mobile and a download on web.
      final path = await FileSaver.instance.saveAs(
        name: 'map-${DateTime.now().millisecondsSinceEpoch}',
        bytes: image,
        fileExtension: 'png',
        mimeType: MimeType.png,
      );
      if (mounted) {
        setState(
          () => _status = switch (path) {
            _ when kIsWeb => 'Downloaded.',
            null => 'Not saved.',
            _ => 'Saved to $path',
          },
        );
      }
    } on Object catch (error) {
      if (mounted) setState(() => _status = 'Saving failed: $error');
    }
  }
}
