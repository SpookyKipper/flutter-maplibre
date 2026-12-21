import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/shared/options.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';

/// The page of a [Showcase]: its map, and its scenes in the info panel to
/// pick from. Only the kiosk plays them as a tour.
class ShowcasePage extends StatefulWidget {
  const ShowcasePage({required this.showcase, super.key});

  final Showcase showcase;

  @override
  State<ShowcasePage> createState() => _ShowcasePageState();
}

class _ShowcasePageState extends State<ShowcasePage> {
  var _scene = 0;

  /// Counts the picks, so that picking the scene that shows flies back to
  /// it.
  var _revision = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ExampleScaffold(
      body: widget.showcase.map(_scene, _revision),
      options: [
        const OptionHeading('Scenes'),
        for (final (i, scene) in widget.showcase.scenes.indexed)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            selected: i == _scene,
            selectedTileColor: theme.colorScheme.secondaryContainer,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
            title: Text(scene.title),
            subtitle: Text(scene.caption),
            onTap: () => setState(() {
              _scene = i;
              _revision++;
            }),
          ),
      ],
    );
  }
}
