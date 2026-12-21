import 'package:maplibre/maplibre.dart';
import 'package:maplibre_debug/maplibre_debug.dart';
import 'package:maplibre_example/animated_markers_page.dart';
import 'package:maplibre_example/animation_page.dart';
import 'package:maplibre_example/controller_page.dart';
import 'package:maplibre_example/controls_page.dart';
import 'package:maplibre_example/cooperative_gestures_page.dart';
import 'package:maplibre_example/debugging_page.dart';
import 'package:maplibre_example/events_page.dart';
import 'package:maplibre_example/features_query_page.dart';
import 'package:maplibre_example/gestures_page.dart';
import 'package:maplibre_example/kiosk_page.dart';
import 'package:maplibre_example/layers_circle_page.dart';
import 'package:maplibre_example/layers_cluster_page.dart';
import 'package:maplibre_example/layers_drag_page.dart';
import 'package:maplibre_example/layers_hover_page.dart';
import 'package:maplibre_example/layers_marker_page.dart';
import 'package:maplibre_example/layers_mixed_page.dart';
import 'package:maplibre_example/layers_polygon_page.dart';
import 'package:maplibre_example/layers_polyline_page.dart';
import 'package:maplibre_example/layers_widget_marker_page.dart';
import 'package:maplibre_example/local_cjk_fonts_page.dart';
import 'package:maplibre_example/menu_page.dart';
import 'package:maplibre_example/offline_page.dart';
import 'package:maplibre_example/parameters_page.dart';
import 'package:maplibre_example/paused_rendering_page.dart';
import 'package:maplibre_example/pmtiles_page.dart';
import 'package:maplibre_example/popup_page.dart';
import 'package:maplibre_example/style_images_page.dart';
import 'package:maplibre_example/style_layers_circle_page.dart';
import 'package:maplibre_example/style_layers_fill_extrusion_page.dart';
import 'package:maplibre_example/style_layers_fill_page.dart';
import 'package:maplibre_example/style_layers_heatmap_page.dart';
import 'package:maplibre_example/style_layers_hillshade_page.dart';
import 'package:maplibre_example/style_layers_hover_page.dart';
import 'package:maplibre_example/style_layers_line_page.dart';
import 'package:maplibre_example/style_layers_raster_page.dart';
import 'package:maplibre_example/style_layers_symbol_page.dart';
import 'package:maplibre_example/style_sources_image_page.dart';
import 'package:maplibre_example/style_sources_type_page.dart';
import 'package:maplibre_example/style_sources_vector_page.dart';
import 'package:maplibre_example/styled_map_page.dart';
import 'package:maplibre_example/terrain_page.dart';
import 'package:maplibre_example/translucent_map_page.dart';
import 'package:maplibre_example/two_maps_page.dart';
import 'package:maplibre_example/user_location_page.dart';
import 'package:maplibre_example/widget_layer_interactive_page.dart';
import 'package:maplibre_example/widget_layer_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // required if using maplibre is embedded in a WebView (windows, macOS)
  WidgetsFlutterBinding.ensureInitialized();
  addTileGridSourceType();
  MapLibreRegistry.addPlugin(const DebugOverlaysPlugin());
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MapLibre Demo',
      initialRoute: MenuPage.location,
      theme: ThemeData(colorSchemeSeed: Colors.blue),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blue,
      ),
      routes: {
        MenuPage.location: (context) => const MenuPage(),
        TranslucentMapPage.location: (context) => const TranslucentMapPage(),
        LocalCjkFontsPage.location: (context) => const LocalCjkFontsPage(),
        PmTilesPage.location: (context) => const PmTilesPage(),
        KioskPage.location: (context) => const KioskPage(),
        AnimationPage.location: (context) => const AnimationPage(),
        GesturesPage.location: (context) => const GesturesPage(),
        CooperativeGesturesPage.location: (context) =>
            const CooperativeGesturesPage(),
        EventsPage.location: (context) => const EventsPage(),
        StyledMapPage.location: (context) => const StyledMapPage(),
        PopupPage.location: (context) => const PopupPage(),
        ControlsPage.location: (context) => const ControlsPage(),
        UserLocationPage.location: (context) => const UserLocationPage(),
        PausedRenderingPage.location: (context) => const PausedRenderingPage(),
        DebuggingPage.location: (context) => const DebuggingPage(),
        WidgetLayerPage.location: (context) => const WidgetLayerPage(),
        WidgetLayerInteractivePage.location: (context) =>
            const WidgetLayerInteractivePage(),
        AnimatedMarkersPage.location: (context) => const AnimatedMarkersPage(),
        OfflinePage.location: (context) => const OfflinePage(),
        StyleLayersSymbolPage.location: (context) =>
            const StyleLayersSymbolPage(),
        StyleImagesPage.location: (context) => const StyleImagesPage(),
        StyleLayersCirclePage.location: (context) =>
            const StyleLayersCirclePage(),
        StyleLayersHeatmapPage.location: (context) =>
            const StyleLayersHeatmapPage(),
        StyleLayersHillshadePage.location: (context) =>
            const StyleLayersHillshadePage(),
        TerrainPage.location: (context) => const TerrainPage(),
        StyleLayersFillPage.location: (context) => const StyleLayersFillPage(),
        StyleLayersHoverPage.location: (context) =>
            const StyleLayersHoverPage(),
        StyleLayersFillExtrusionPage.location: (context) =>
            const StyleLayersFillExtrusionPage(),
        StyleLayersRasterPage.location: (context) =>
            const StyleLayersRasterPage(),
        StyleSourcesImagePage.location: (context) =>
            const StyleSourcesImagePage(),
        StyleSourcesVectorPage.location: (context) =>
            const StyleSourcesVectorPage(),
        StyleSourcesTypePage.location: (context) =>
            const StyleSourcesTypePage(),
        StyleLayersLinePage.location: (context) => const StyleLayersLinePage(),
        LayersMixedPage.location: (context) => const LayersMixedPage(),
        LayersCirclePage.location: (context) => const LayersCirclePage(),
        LayersMarkerPage.location: (context) => const LayersMarkerPage(),
        LayersClusterPage.location: (context) => const LayersClusterPage(),
        LayersDragPage.location: (context) => const LayersDragPage(),
        LayersHoverPage.location: (context) => const LayersHoverPage(),
        LayersWidgetMarkerPage.location: (context) =>
            const LayersWidgetMarkerPage(),
        LayersPolylinePage.location: (context) => const LayersPolylinePage(),
        LayersPolygonPage.location: (context) => const LayersPolygonPage(),
        ParametersPage.location: (context) => const ParametersPage(),
        FeaturesQueryPage.location: (context) => const FeaturesQueryPage(),
        ControllerPage.location: (context) => const ControllerPage(),
        TwoMapsPage.location: (context) => const TwoMapsPage(),
      },
    );
  }
}
