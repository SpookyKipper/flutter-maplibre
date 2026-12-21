import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/data.dart';
import 'package:material_ui/material_ui.dart';

/// Maps in a list that scrolls.
@immutable
class ScrollViewPage extends StatelessWidget {
  const ScrollViewPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExampleScaffold(
      info: const Text(
        'The first map takes every drag that starts on it, as it can pan, and '
        'the scroll wheel zooms it. The second map has cooperative gestures: '
        'one finger and the scroll wheel scroll the list, two fingers or Ctrl '
        'or Cmd with the wheel move the map. The third map turns its gestures '
        'off, so the list always scrolls over it.',
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 3; i++) _Paragraph(i),
          Text('An interactive map', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          const _MapCard(
            options: MapOptions(
              style: ExampleData.liberty,
              initCamera: CameraUpdate.position(
                center: Geographic(lon: -9.14, lat: 38.71),
                zoom: 12,
              ),
            ),
          ),
          for (var i = 3; i < 5; i++) _Paragraph(i),
          Text('Cooperative gestures', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          const _MapCard(
            options: MapOptions(
              style: ExampleData.liberty,
              initCamera: CameraUpdate.position(
                center: Geographic(lon: 18.42, lat: -33.93),
                zoom: 11,
              ),
              gestures: MapGestures.cooperative(),
            ),
          ),
          for (var i = 5; i < 7; i++) _Paragraph(i),
          Text('A static map', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          const _MapCard(
            options: MapOptions(
              style: ExampleData.positron,
              initCamera: CameraUpdate.position(
                center: Geographic(lon: 135.77, lat: 35.01),
                zoom: 12,
              ),
              movements: .none(),
              gestures: .none(),
            ),
          ),
          for (var i = 7; i < 10; i++) _Paragraph(i),
        ],
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({required this.options});

  final MapOptions options;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        height: 320,
        child: MapLibreMap(
          options: options,
          children: const [SourceAttribution()],
        ),
      ),
    ),
  );
}

class _Paragraph extends StatelessWidget {
  const _Paragraph(this.index);

  final int index;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      'Paragraph ${index + 1}. A list with text and maps, as in an article '
      'or a details page of an app. Scroll past the maps with a finger, a '
      'trackpad or the mouse wheel to see how each of them shares the '
      'gestures with the list.',
      style: Theme.of(context).textTheme.bodyMedium,
    ),
  );
}
