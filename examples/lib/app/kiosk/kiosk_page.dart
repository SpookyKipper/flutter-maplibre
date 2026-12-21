import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/examples.dart';
import 'package:maplibre_example/app/kiosk/scene_player.dart';
import 'package:maplibre_example/app/shell.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Tours the showcases with a caption per scene: the home page of the app,
/// and on its own at [path], e.g. embedded on the website.
///
/// Any touch, scroll or key stops the tour; it plays on after [idle]
/// without input.
///
/// URL parameters: `showcase` (the id to start with), `idle` (seconds),
/// `captions` (`false` hides them) and `embedded` (`true` gives the maps
/// cooperative gestures, so that the page around an embedded kiosk still
/// scrolls).
class KioskPage extends StatefulWidget {
  const KioskPage({
    this.start,
    this.idle = const Duration(seconds: 15),
    this.captions = true,
    this.embedded = false,
    this.inShell = false,
    super.key,
  });

  /// Reads the URL parameters.
  factory KioskPage.fromParameters(
    Map<String, String> parameters, {
    bool inShell = false,
  }) {
    final idle = int.tryParse(parameters['idle'] ?? '');
    return KioskPage(
      start: parameters['showcase'],
      idle: Duration(seconds: idle ?? 15),
      captions: parameters['captions'] != 'false',
      embedded: parameters['embedded'] == 'true',
      inShell: inShell,
    );
  }

  static const path = '/kiosk';

  /// The id of the showcase to start with.
  final String? start;
  final Duration idle;
  final bool captions;

  /// Whether the kiosk is embedded in a page that scrolls, so that its
  /// maps take cooperative gestures.
  final bool embedded;

  /// Whether the kiosk is the home page in the app shell, beside its menu.
  final bool inShell;

  @override
  State<KioskPage> createState() => _KioskPageState();
}

class _KioskPageState extends State<KioskPage> {
  late final ScenePlayer _player = ScenePlayer(
    holds: [
      for (final showcase in kioskShowcases)
        [for (final scene in showcase.scenes) scene.hold],
    ],
    idle: widget.idle,
    showcase: kioskShowcases.indexWhere((s) => s.id == widget.start),
  )..play();

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: exampleTheme(Brightness.dark),
      child: SceneInputListener(
        player: _player,
        autofocus: true,
        child: ListenableBuilder(
          listenable: _player,
          builder: (context, _) {
            final showcase = kioskShowcases[_player.showcase];
            final menuButton =
                widget.inShell && !AppShell.menuIsPermanent(context);
            return Material(
              color: Brand.darkBackground,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 900),
                      child: KeyedSubtree(
                        key: ValueKey(showcase.id),
                        child: ShowcaseGestures(
                          gestures: widget.embedded
                              ? const MapGestures.cooperative()
                              : const MapGestures(),
                          child: ShowcaseInset(
                            // Below the menu button.
                            top: menuButton ? 56 : 0,
                            child: showcase.map(
                              _player.scene,
                              _player.revision,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (menuButton)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: SafeArea(
                        child: IconButton.filled(
                          tooltip: 'Menu',
                          icon: const Icon(Icons.menu),
                          onPressed: () => Scaffold.of(context).openDrawer(),
                        ),
                      ),
                    ),
                  if (widget.captions)
                    Positioned(
                      left: 12,
                      bottom: 12,
                      child: _Caption(
                        showcase: showcase,
                        scene: _player.scene,
                        paused: _player.paused,
                        openLabel: widget.inShell
                            ? 'Open the showcase'
                            : 'Open in the demo',
                        onOpen: () => _open(showcase),
                        onPrevious: _player.previous,
                        onNext: _player.next,
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Opens the page of [showcase], in the whole browser tab if the kiosk is
  /// on its own, e.g. embedded in another page.
  void _open(Showcase showcase) {
    final path = examplePathOf(showcase);
    if (kIsWeb && !widget.inShell) {
      launchUrl(Uri.base.replace(fragment: path), webOnlyWindowName: '_top');
    } else {
      context.go(path);
    }
  }
}

class _Caption extends StatelessWidget {
  const _Caption({
    required this.showcase,
    required this.scene,
    required this.paused,
    required this.openLabel,
    required this.onOpen,
    required this.onPrevious,
    required this.onNext,
  });

  final Showcase showcase;
  final int scene;
  final bool paused;
  final String openLabel;
  final VoidCallback onOpen;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = showcase.scenes[scene];
    final maxWidth = (MediaQuery.sizeOf(context).width - 24).clamp(0.0, 380.0);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Material(
        color: Brand.darkBackground.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 250),
            alignment: Alignment.bottomLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  showcase.title.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Brand.lightBlue,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(current.title, style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(current.caption, style: theme.textTheme.bodySmall),
                const SizedBox(height: 4),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Previous',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_left),
                      onPressed: onPrevious,
                    ),
                    for (var i = 0; i < showcase.scenes.length; i++)
                      Container(
                        width: i == scene ? 16 : 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: i == scene
                              ? Brand.lightBlue
                              : Colors.white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Next',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.chevron_right),
                      onPressed: onNext,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        paused ? 'Paused, continues when you stop' : '',
                        style: theme.textTheme.labelSmall,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(onPressed: onOpen, child: Text(openLabel)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
