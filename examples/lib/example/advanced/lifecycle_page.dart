import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:material_ui/material_ui.dart';

/// A map that is resized, hidden, shown, removed and opened in a dialog.
@immutable
class LifecyclePage extends StatefulWidget {
  const LifecyclePage({super.key});

  @override
  State<LifecyclePage> createState() => _LifecyclePageState();
}

const _options = MapOptions(
  style: ExampleData.liberty,
  initCamera: CameraUpdate.position(
    center: Geographic(lon: 14.42, lat: 50.087),
    zoom: 13,
  ),
);

class _LifecyclePageState extends State<LifecyclePage>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 2, vsync: this);
  var _mounted = true;
  var _visible = true;
  var _size = 1.0;
  var _created = 0;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ExampleScaffold(
      info: const Text(
        'A map keeps its style, camera and tiles while it is resized, hidden '
        'with Visibility or in a tab that is not shown, and pauses rendering '
        'meanwhile. Removing it from the tree disposes it; adding it again '
        'creates a new map.',
      ),
      options: [
        OptionSwitch(
          label: 'In the tree',
          value: _mounted,
          onChanged: (value) => setState(() => _mounted = value),
        ),
        OptionSwitch(
          label: 'Visible',
          value: _visible,
          onChanged: (value) => setState(() => _visible = value),
        ),
        OptionSlider(
          label: 'Size',
          value: _size,
          min: 0.2,
          max: 1,
          format: (value) => '${(value * 100).round()} %',
          onChanged: (value) => setState(() => _size = value),
        ),
        OptionButtons(
          children: [
            OutlinedButton.icon(
              onPressed: _openDialog,
              icon: const Icon(Icons.open_in_new),
              label: const Text('Map in a dialog'),
            ),
          ],
        ),
        OptionStatus('Maps created: $_created'),
      ],
      body: Column(
        children: [
          TabBar(
            controller: _tabs,
            tabs: const [
              Tab(text: 'Map'),
              Tab(text: 'Another tab'),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              // Swiping would move the map instead.
              physics: const NeverScrollableScrollPhysics(),
              children: [
                // TabBarView disposes the pages it doesn't show, unless they
                // ask to be kept alive.
                _KeepAlive(
                  child: Center(
                    child: FractionallySizedBox(
                      widthFactor: _size,
                      heightFactor: _size,
                      child: !_mounted
                          ? const Center(child: Text('No map in the tree'))
                          : Visibility(
                              visible: _visible,
                              maintainState: true,
                              child: MapLibreMap(
                                options: _options,
                                onMapCreated: (_) => setState(() => _created++),
                                children: const [SourceAttribution()],
                              ),
                            ),
                    ),
                  ),
                ),
                const Center(
                  child: Text(
                    'The map of the first tab pauses while this one shows.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openDialog() => showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        width: 480,
        height: 360,
        child: Stack(
          children: [
            const MapLibreMap(
              options: _options,
              children: [SourceAttribution()],
            ),
            Positioned(
              top: 8,
              right: 8,
              child: IconButton.filled(
                tooltip: 'Close',
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KeepAlive extends StatefulWidget {
  const _KeepAlive({required this.child});

  final Widget child;

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
