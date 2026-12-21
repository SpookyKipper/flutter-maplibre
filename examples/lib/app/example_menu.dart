import 'package:go_router/go_router.dart';
import 'package:maplibre_example/app/catalog.dart';
import 'package:maplibre_example/app/examples.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// The list of every example, grouped by [Category], with a search field.
class ExampleMenu extends StatefulWidget {
  const ExampleMenu({required this.location, this.inDrawer = false, super.key});

  /// The path of the open page, which the menu highlights.
  final String location;

  /// Whether the menu is in a drawer, which closes when a page is picked.
  final bool inDrawer;

  @override
  State<ExampleMenu> createState() => _ExampleMenuState();
}

class _ExampleMenuState extends State<ExampleMenu> {
  final _search = TextEditingController();
  var _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final matches = [
      for (final example in supportedExamples)
        if (_matches(example)) example,
    ];
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            InkWell(
              onTap: () => _open('/'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Row(
                  children: [
                    Image.asset(
                      Brand.logo(theme.brightness),
                      height: 36,
                      semanticLabel: 'MapLibre',
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        'for Flutter',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: TextField(
                controller: _search,
                decoration: InputDecoration(
                  hintText: 'Search examples',
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: const OutlineInputBorder(),
                  suffixIcon: _query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear',
                          icon: const Icon(Icons.clear),
                          onPressed: () => setState(() {
                            _search.clear();
                            _query = '';
                          }),
                        ),
                ),
                onChanged: (value) => setState(() => _query = value.trim()),
              ),
            ),
            Expanded(
              child: matches.isEmpty
                  ? const Center(child: Text('No example matches.'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                      children: [
                        for (final category in Category.values)
                          ..._category(category, matches),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _category(Category category, List<Example> matches) {
    final entries = matches.where((e) => e.category == category).toList();
    if (entries.isEmpty) return const [];
    final theme = Theme.of(context);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          category.title,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
      for (final example in entries)
        ListTile(
          dense: true,
          leading: Icon(example.icon),
          title: Text(example.title),
          subtitle: Text(
            example.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          selected: example.path == widget.location,
          selectedTileColor: theme.colorScheme.secondaryContainer,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
          ),
          onTap: () => _open(example.path),
        ),
    ];
  }

  bool _matches(Example example) {
    if (_query.isEmpty) return true;
    final query = _query.toLowerCase();
    return example.title.toLowerCase().contains(query) ||
        example.description.toLowerCase().contains(query) ||
        example.category.title.toLowerCase().contains(query);
  }

  void _open(String path) {
    if (widget.inDrawer) Navigator.of(context).pop();
    context.go(path);
  }
}
