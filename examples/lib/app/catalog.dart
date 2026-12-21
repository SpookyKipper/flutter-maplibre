import 'package:material_ui/material_ui.dart';

/// The groups of the menu, in the order they are listed.
enum Category {
  showcase('Showcases'),
  map('Map and camera'),
  annotations('Annotation layers'),
  widgets('Widgets on the map'),
  style('Style'),
  sources('Sources'),
  data('Data and queries'),
  location('Location, offline and network'),
  advanced('Advanced and edge cases');

  const Category(this.title);

  /// The heading of the group in the menu.
  final String title;
}

/// An example page of the app, as the menu lists it and the router shows
/// it.
@immutable
class Example {
  const Example({
    required this.category,
    required this.path,
    required this.title,
    required this.description,
    required this.icon,
    required this.source,
    required this.builder,
    this.isSupported,
  });

  final Category category;

  /// The route of the page, e.g. `/showcase/globe`.
  final String path;

  /// The title in the menu and above the page.
  final String title;

  /// One sentence on what the page shows, below the title in the menu and
  /// on top of the info panel.
  final String description;

  final IconData icon;

  /// The file of the page, relative to `examples/lib/example/`, for the
  /// link to its source.
  final String source;

  /// Builds the page.
  final Widget Function() builder;

  /// Whether the page works on this platform. Null if it works everywhere.
  final bool Function()? isSupported;

  /// Whether the menu lists the page on this platform.
  bool get supported => isSupported?.call() ?? true;

  /// The source file of the page on GitHub.
  Uri get sourceUrl => Uri.parse(
    'https://github.com/maplibre/flutter-maplibre/blob/main/examples/lib/'
    'example/$source',
  );
}
