import 'package:maplibre_example/app/example_menu.dart';
import 'package:material_ui/material_ui.dart';

/// From this width on, the menu stays visible next to the page.
const menuBreakpoint = 840.0;

/// Whether the page shows its map alone, without the menu, the header and
/// the panel, e.g. after a tap on the fullscreen button of the map.
final ValueNotifier<bool> appFullscreen = ValueNotifier(false);

/// The app around every example page: the menu on the left, permanent on
/// wide windows and a drawer on narrow ones. An [embedded] page, e.g. in the
/// docs, shows no menu.
class AppShell extends StatelessWidget {
  const AppShell({
    required this.location,
    required this.child,
    this.embedded = false,
    super.key,
  });

  /// The path of the page that [child] shows, which the menu highlights.
  final String location;

  final Widget child;

  /// Whether the page is embedded in another page, from the URL parameter
  /// `embedded=true`.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return _MenuScope(
        permanent: true,
        embedded: true,
        child: Scaffold(body: child),
      );
    }
    final permanent = MediaQuery.sizeOf(context).width >= menuBreakpoint;
    final menu = ExampleMenu(location: location, inDrawer: !permanent);
    return ValueListenableBuilder(
      valueListenable: appFullscreen,
      builder: (context, fullscreen, _) => _MenuScope(
        permanent: permanent,
        child: Scaffold(
          drawer: permanent || fullscreen
              ? null
              : Drawer(width: 320, child: menu),
          body: Row(
            children: [
              if (permanent && !fullscreen) ...[
                SizedBox(width: 300, child: menu),
                const VerticalDivider(width: 1),
              ],
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }

  /// Whether the menu is permanently visible, so that pages need no button
  /// to open it.
  static bool menuIsPermanent(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MenuScope>()?.permanent ??
      true;

  /// Whether the page is embedded in another page, see [embedded].
  static bool isEmbedded(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MenuScope>()?.embedded ??
      false;
}

class _MenuScope extends InheritedWidget {
  const _MenuScope({
    required this.permanent,
    required super.child,
    this.embedded = false,
  });

  final bool permanent;
  final bool embedded;

  @override
  bool updateShouldNotify(_MenuScope oldWidget) =>
      permanent != oldWidget.permanent || embedded != oldWidget.embedded;
}

/// The bar on top of a page: a button for the menu on narrow windows, the
/// title, a subtitle and [actions].
class PageHeader extends StatelessWidget {
  const PageHeader({
    required this.title,
    this.subtitle,
    this.actions = const [],
    super.key,
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = this.subtitle;
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 56,
          child: Row(
            children: [
              if (!AppShell.menuIsPermanent(context))
                IconButton(
                  tooltip: 'Menu',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                )
              else
                const SizedBox(width: 8),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              ...actions,
              const SizedBox(width: 4),
            ],
          ),
        ),
      ),
    );
  }
}
