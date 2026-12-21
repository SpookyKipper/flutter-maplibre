import 'package:go_router/go_router.dart';
import 'package:maplibre_example/app/example_scaffold.dart';
import 'package:maplibre_example/app/examples.dart';
import 'package:maplibre_example/app/kiosk/kiosk_page.dart';
import 'package:maplibre_example/app/shell.dart';

/// The routes of the app: the kiosk on its own, and every example in the
/// [AppShell].
final router = GoRouter(
  redirect: (context, state) => legacyPaths[state.uri.path],
  onException: (context, state, router) => router.go('/'),
  routes: [
    GoRoute(
      path: KioskPage.path,
      builder: (context, state) =>
          KioskPage.fromParameters(state.uri.queryParameters),
    ),
    ShellRoute(
      builder: (context, state, child) => AppShell(
        location: state.uri.path,
        embedded: state.uri.queryParameters['embedded'] == 'true',
        child: child,
      ),
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => KioskPage.fromParameters(
            state.uri.queryParameters,
            inShell: true,
          ),
        ),
        for (final example in supportedExamples)
          GoRoute(
            path: example.path,
            pageBuilder: (context, state) => NoTransitionPage(
              key: state.pageKey,
              child: ExampleScope(example: example, child: example.builder()),
            ),
          ),
      ],
    ),
  ],
);

/// The paths of earlier versions of the app, which the docs and bookmarks
/// may still link, and the paths of their pages now.
const legacyPaths = {
  '/popup': '/widgets/popups',
  '/controls': '/map/controls',
  '/cooperative-gestures': '/advanced/scroll-view',
  '/layers/cluster': '/annotations/clusters',
  '/styled-map': '/map/styles',
  '/controller': '/map/camera',
  '/parameters': '/map/interaction',
  '/gestures': '/map/interaction',
  '/events': '/map/events',
  '/layers/circle': '/annotations/layers?type=circle',
  '/layers/marker': '/annotations/layers?type=marker',
  '/layers/polygon': '/annotations/layers?type=polygon',
  '/layers/polyline': '/annotations/layers?type=polyline',
  '/layers/mixed': '/annotations/layers',
  '/layers/drag': '/annotations/interaction',
  '/layers/hover': '/annotations/interaction',
  '/layers/widget-marker': '/annotations/widget-icon',
  '/widget-layer': '/widgets/widget-layer',
  '/widget-layer-interactive': '/widgets/widget-layer',
  '/animated-markers': '/widgets/animated-markers',
  '/style-layers/circle': '/style/layers/circle',
  '/style-layers/fill': '/style/layers/fill',
  '/style-layers/fill-extrusion': '/style/layers/fill-extrusion',
  '/style-layers/heatmap': '/style/layers/heatmap',
  '/style-layers/hillshade': '/style/layers/hillshade',
  '/style-layers/line': '/style/layers/line',
  '/style-layers/raster': '/style/layers/raster',
  '/style-layers/symbol': '/style/layers/symbol',
  '/style-layers/hover': '/style/feature-state',
  '/style-images': '/style/images',
  '/animation': '/style/line-gradient',
  '/local-cjk-fonts': '/style/labels',
  '/terrain': '/style/terrain',
  '/style-sources/vector': '/sources/tiles',
  '/style-sources/image': '/sources/image',
  '/pmtiles': '/sources/tiles',
  '/features/query': '/data/query',
  '/user-location': '/location/user-location',
  '/offline': '/location/offline',
  '/two-maps': '/advanced/two-maps',
  '/paused-rendering': '/advanced/paused-rendering',
  '/debugging': '/advanced/debugging',
};
