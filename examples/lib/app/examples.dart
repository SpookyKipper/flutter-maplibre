import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/catalog.dart';
import 'package:maplibre_example/example/advanced/debugging_page.dart';
import 'package:maplibre_example/example/advanced/lifecycle_page.dart';
import 'package:maplibre_example/example/advanced/paused_rendering_page.dart';
import 'package:maplibre_example/example/advanced/scroll_view_page.dart';
import 'package:maplibre_example/example/advanced/style_switching_page.dart';
import 'package:maplibre_example/example/advanced/two_maps_page.dart';
import 'package:maplibre_example/example/annotations/annotation_layers_page.dart';
import 'package:maplibre_example/example/annotations/click_hover_drag_page.dart';
import 'package:maplibre_example/example/annotations/clusters_page.dart';
import 'package:maplibre_example/example/annotations/many_markers_page.dart';
import 'package:maplibre_example/example/annotations/widget_icon_page.dart';
import 'package:maplibre_example/example/data/measure_page.dart';
import 'package:maplibre_example/example/data/query_features_page.dart';
import 'package:maplibre_example/example/data/snapshot_page.dart';
import 'package:maplibre_example/example/location/network_page.dart';
import 'package:maplibre_example/example/location/offline_page.dart';
import 'package:maplibre_example/example/location/user_location_page.dart';
import 'package:maplibre_example/example/map/camera_page.dart';
import 'package:maplibre_example/example/map/controls_page.dart';
import 'package:maplibre_example/example/map/events_page.dart';
import 'package:maplibre_example/example/map/interaction_page.dart';
import 'package:maplibre_example/example/map/map_styles_page.dart';
import 'package:maplibre_example/example/showcase/city_showcase.dart';
import 'package:maplibre_example/example/showcase/earthquakes_showcase.dart';
import 'package:maplibre_example/example/showcase/flights_showcase.dart';
import 'package:maplibre_example/example/showcase/globe_showcase.dart';
import 'package:maplibre_example/example/showcase/mountains_showcase.dart';
import 'package:maplibre_example/example/showcase/summits_showcase.dart';
import 'package:maplibre_example/example/sources/geojson_page.dart';
import 'package:maplibre_example/example/sources/image_source_page.dart';
import 'package:maplibre_example/example/sources/source_type_page.dart';
import 'package:maplibre_example/example/sources/tile_sources_page.dart';
import 'package:maplibre_example/example/style/expressions_page.dart';
import 'package:maplibre_example/example/style/feature_state_page.dart';
import 'package:maplibre_example/example/style/labels_page.dart';
import 'package:maplibre_example/example/style/layers/circle_layer_page.dart';
import 'package:maplibre_example/example/style/layers/color_relief_layer_page.dart';
import 'package:maplibre_example/example/style/layers/fill_extrusion_layer_page.dart';
import 'package:maplibre_example/example/style/layers/fill_layer_page.dart';
import 'package:maplibre_example/example/style/layers/heatmap_layer_page.dart';
import 'package:maplibre_example/example/style/layers/hillshade_layer_page.dart';
import 'package:maplibre_example/example/style/layers/line_layer_page.dart';
import 'package:maplibre_example/example/style/layers/raster_layer_page.dart';
import 'package:maplibre_example/example/style/layers/symbol_layer_page.dart';
import 'package:maplibre_example/example/style/line_gradient_page.dart';
import 'package:maplibre_example/example/style/projection_page.dart';
import 'package:maplibre_example/example/style/sky_light_fog_page.dart';
import 'package:maplibre_example/example/style/style_images_page.dart';
import 'package:maplibre_example/example/style/terrain_page.dart';
import 'package:maplibre_example/example/widgets/animated_markers_page.dart';
import 'package:maplibre_example/example/widgets/globe_terrain_widgets_page.dart';
import 'package:maplibre_example/example/widgets/popups_page.dart';
import 'package:maplibre_example/example/widgets/widget_layer_page.dart';
import 'package:maplibre_example/shared/showcase.dart';
import 'package:maplibre_example/shared/showcase_page.dart';
import 'package:material_ui/material_ui.dart';

/// The showcases that the kiosk tours, in order.
final List<Showcase> kioskShowcases = [
  globeShowcase,
  cityShowcase,
  mountainsShowcase,
  earthquakesShowcase,
  flightsShowcase,
  summitsShowcase,
];

/// Every example of the app, in the order of the menu.
final List<Example> examples = [
  _showcase(globeShowcase, Icons.public, 'globe_showcase.dart'),
  _showcase(cityShowcase, Icons.location_city, 'city_showcase.dart'),
  _showcase(mountainsShowcase, Icons.terrain, 'mountains_showcase.dart'),
  _showcase(earthquakesShowcase, Icons.blur_on, 'earthquakes_showcase.dart'),
  _showcase(flightsShowcase, Icons.flight, 'flights_showcase.dart'),
  _showcase(summitsShowcase, Icons.landscape, 'summits_showcase.dart'),
  const Example(
    category: Category.map,
    path: '/map/styles',
    title: 'Map styles',
    description: 'Switch between styles of several tile providers.',
    icon: Icons.palette,
    source: 'map/map_styles_page.dart',
    builder: MapStylesPage.new,
  ),
  const Example(
    category: Category.map,
    path: '/map/camera',
    title: 'Camera',
    description: 'Jump, ease, fly, fit bounds, orbit and look at a point.',
    icon: Icons.videocam,
    source: 'map/camera_page.dart',
    builder: CameraPage.new,
  ),
  const Example(
    category: Category.map,
    path: '/map/interaction',
    title: 'Interaction options',
    description: 'Movements, gestures and the limits of the camera.',
    icon: Icons.back_hand,
    source: 'map/interaction_page.dart',
    builder: InteractionPage.new,
  ),
  const Example(
    category: Category.map,
    path: '/map/controls',
    title: 'Map controls',
    description: 'Compass, buttons, scale bar and attribution.',
    icon: Icons.control_camera,
    source: 'map/controls_page.dart',
    builder: ControlsPage.new,
  ),
  const Example(
    category: Category.map,
    path: '/map/events',
    title: 'Events',
    description: 'A live log of every event of the map.',
    icon: Icons.notifications,
    source: 'map/events_page.dart',
    builder: EventsPage.new,
  ),
  const Example(
    category: Category.annotations,
    path: '/annotations/layers',
    title: 'Annotation layers',
    description:
        'Markers, circles, polylines and polygons, declared as '
        'widgets.',
    icon: Icons.layers,
    source: 'annotations/annotation_layers_page.dart',
    builder: AnnotationLayersPage.new,
  ),
  const Example(
    category: Category.annotations,
    path: '/annotations/interaction',
    title: 'Click, hover and drag',
    description: 'Annotations that react to taps, the mouse and drags.',
    icon: Icons.touch_app,
    source: 'annotations/click_hover_drag_page.dart',
    builder: ClickHoverDragPage.new,
  ),
  const Example(
    category: Category.annotations,
    path: '/annotations/clusters',
    title: 'Clusters',
    description: 'Nearby markers merged into clusters that break up on tap.',
    icon: Icons.bubble_chart,
    source: 'annotations/clusters_page.dart',
    builder: ClustersPage.new,
  ),
  const Example(
    category: Category.annotations,
    path: '/annotations/widget-icon',
    title: 'Widget as marker icon',
    description: 'A Flutter widget drawn into the icon of a marker layer.',
    icon: Icons.add_photo_alternate,
    source: 'annotations/widget_icon_page.dart',
    builder: WidgetIconPage.new,
  ),
  const Example(
    category: Category.annotations,
    path: '/annotations/many-markers',
    title: 'Many markers',
    description:
        'Up to 100,000 points, to test layers and widgets under '
        'load.',
    icon: Icons.scatter_plot,
    source: 'annotations/many_markers_page.dart',
    builder: ManyMarkersPage.new,
  ),
  const Example(
    category: Category.widgets,
    path: '/widgets/widget-layer',
    title: 'Widget layer',
    description:
        'Flutter widgets on the map: upright, rotating, flat and '
        'draggable.',
    icon: Icons.widgets,
    source: 'widgets/widget_layer_page.dart',
    builder: WidgetLayerPage.new,
  ),
  const Example(
    category: Category.widgets,
    path: '/widgets/popups',
    title: 'Popups',
    description: 'Widget popups on tap, on hover and attached to a marker.',
    icon: Icons.chat_bubble,
    source: 'widgets/popups_page.dart',
    builder: PopupsPage.new,
  ),
  const Example(
    category: Category.widgets,
    path: '/widgets/animated-markers',
    title: 'Animated markers',
    description: 'Widgets that move smoothly to positions of a live feed.',
    icon: Icons.navigation,
    source: 'widgets/animated_markers_page.dart',
    builder: AnimatedMarkersPage.new,
  ),
  const Example(
    category: Category.widgets,
    path: '/widgets/globe-and-terrain',
    title: 'Widgets on globe and terrain',
    description: 'Widgets that follow the globe and stand on 3D terrain.',
    icon: Icons.travel_explore,
    source: 'widgets/globe_terrain_widgets_page.dart',
    builder: GlobeTerrainWidgetsPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/circle',
    title: 'Circle layer',
    description: 'Points of a source as circles.',
    icon: Icons.circle_outlined,
    source: 'style/layers/circle_layer_page.dart',
    builder: CircleLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/fill',
    title: 'Fill layer',
    description: 'Polygons of a source, filled and outlined.',
    icon: Icons.format_color_fill,
    source: 'style/layers/fill_layer_page.dart',
    builder: FillLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/fill-extrusion',
    title: 'Fill extrusion layer',
    description: 'Polygons extruded into 3D, here an indoor map.',
    icon: Icons.view_in_ar,
    source: 'style/layers/fill_extrusion_layer_page.dart',
    builder: FillExtrusionLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/heatmap',
    title: 'Heatmap layer',
    description: 'The density of points as a heatmap.',
    icon: Icons.blur_circular,
    source: 'style/layers/heatmap_layer_page.dart',
    builder: HeatmapLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/hillshade',
    title: 'Hillshade layer',
    description: 'Shaded relief from elevation data.',
    icon: Icons.filter_hdr,
    source: 'style/layers/hillshade_layer_page.dart',
    builder: HillshadeLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/color-relief',
    title: 'Color relief layer',
    description: 'Elevation colored by height, from elevation data.',
    icon: Icons.gradient,
    source: 'style/layers/color_relief_layer_page.dart',
    builder: ColorReliefLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/line',
    title: 'Line layer',
    description: 'Lines of a vector tile source: railways, styled live.',
    icon: Icons.timeline,
    source: 'style/layers/line_layer_page.dart',
    builder: LineLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/raster',
    title: 'Raster layer',
    description: 'Raster tiles, e.g. satellite imagery.',
    icon: Icons.satellite_alt,
    source: 'style/layers/raster_layer_page.dart',
    builder: RasterLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/layers/symbol',
    title: 'Symbol layer',
    description: 'Icons and labels of a source.',
    icon: Icons.place,
    source: 'style/layers/symbol_layer_page.dart',
    builder: SymbolLayerPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/line-gradient',
    title: 'Line gradient',
    description: 'A line colored along its length, and drawn as it grows.',
    icon: Icons.show_chart,
    source: 'style/line_gradient_page.dart',
    builder: LineGradientPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/expressions',
    title: 'Expressions and filters',
    description: 'Data-driven styling and filters, also by global state.',
    icon: Icons.functions,
    source: 'style/expressions_page.dart',
    builder: ExpressionsPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/labels',
    title: 'Labels and fonts',
    description: 'Label language, rich text and local CJK fonts.',
    icon: Icons.translate,
    source: 'style/labels_page.dart',
    builder: LabelsPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/images',
    title: 'Style images',
    description: 'Add, update and resolve missing images of the style.',
    icon: Icons.image,
    source: 'style/style_images_page.dart',
    builder: StyleImagesPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/feature-state',
    title: 'Feature state',
    description: 'Highlight features on hover with feature state.',
    icon: Icons.ads_click,
    source: 'style/feature_state_page.dart',
    builder: FeatureStatePage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/terrain',
    title: '3D terrain',
    description: 'Satellite imagery on terrain, and the elevation of a tap.',
    icon: Icons.terrain,
    source: 'style/terrain_page.dart',
    builder: TerrainPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/sky-light-fog',
    title: 'Sky, light and fog',
    description: 'Every property of the sky and the light of a style.',
    icon: Icons.wb_twilight,
    source: 'style/sky_light_fog_page.dart',
    builder: SkyLightFogPage.new,
  ),
  const Example(
    category: Category.style,
    path: '/style/projection',
    title: 'Projection',
    description:
        'Mercator, globe, and a globe that turns flat when zoomed '
        'in.',
    icon: Icons.language,
    source: 'style/projection_page.dart',
    builder: ProjectionPage.new,
  ),
  const Example(
    category: Category.sources,
    path: '/sources/geojson',
    title: 'GeoJSON source',
    description: 'Inline, URL and live-updated GeoJSON data.',
    icon: Icons.data_object,
    source: 'sources/geojson_page.dart',
    builder: GeoJsonPage.new,
  ),
  const Example(
    category: Category.sources,
    path: '/sources/tiles',
    title: 'Tile sources',
    description: 'Vector tiles, PMTiles and raster tiles.',
    icon: Icons.grid_view,
    source: 'sources/tile_sources_page.dart',
    builder: TileSourcesPage.new,
  ),
  const Example(
    category: Category.sources,
    path: '/sources/image',
    title: 'Image source',
    description: 'Images on the map, and an animated weather radar.',
    icon: Icons.photo,
    source: 'sources/image_source_page.dart',
    builder: ImageSourcePage.new,
  ),
  const Example(
    category: Category.sources,
    path: '/sources/type',
    title: 'Source type',
    description: 'A source type of the app whose tiles come from Dart.',
    icon: Icons.grid_on,
    source: 'sources/source_type_page.dart',
    builder: SourceTypePage.new,
  ),
  const Example(
    category: Category.data,
    path: '/data/query',
    title: 'Query features',
    description: 'Read the features under the pointer or in a source.',
    icon: Icons.manage_search,
    source: 'data/query_features_page.dart',
    builder: QueryFeaturesPage.new,
  ),
  const Example(
    category: Category.data,
    path: '/data/measure',
    title: 'Measure distances',
    description: 'Tap points to measure the length of a path.',
    icon: Icons.straighten,
    source: 'data/measure_page.dart',
    builder: MeasurePage.new,
  ),
  const Example(
    category: Category.data,
    path: '/data/snapshot',
    title: 'Snapshot',
    description: 'Take an image of the map, preview and save it.',
    icon: Icons.photo_camera,
    source: 'data/snapshot_page.dart',
    builder: SnapshotPage.new,
  ),
  const Example(
    category: Category.location,
    path: '/location/user-location',
    title: 'User location',
    description: 'Show and track the location of the device.',
    icon: Icons.my_location,
    source: 'location/user_location_page.dart',
    builder: UserLocationPage.new,
  ),
  const Example(
    category: Category.location,
    path: '/location/offline',
    title: 'Offline regions',
    description: 'Download regions to use the map without a network.',
    icon: Icons.download_for_offline,
    source: 'location/offline_page.dart',
    builder: OfflinePage.new,
    isSupported: _offlineSupported,
  ),
  const Example(
    category: Category.location,
    path: '/location/network',
    title: 'Network',
    description: 'Go offline and change requests of the map.',
    icon: Icons.wifi,
    source: 'location/network_page.dart',
    builder: NetworkPage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/two-maps',
    title: 'Two maps',
    description: 'Two maps side by side, one following the other.',
    icon: Icons.looks_two,
    source: 'advanced/two_maps_page.dart',
    builder: TwoMapsPage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/paused-rendering',
    title: 'Paused rendering',
    description: 'Maps that stop rendering while they are hidden.',
    icon: Icons.pause_circle,
    source: 'advanced/paused_rendering_page.dart',
    builder: PausedRenderingPage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/debugging',
    title: 'Debugging',
    description: 'The warnings and errors of the map log.',
    icon: Icons.bug_report,
    source: 'advanced/debugging_page.dart',
    builder: DebuggingPage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/scroll-view',
    title: 'Map in a scroll view',
    description: 'A map in a list that shares its gestures.',
    icon: Icons.swap_vert,
    source: 'advanced/scroll_view_page.dart',
    builder: ScrollViewPage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/lifecycle',
    title: 'Map lifecycle',
    description: 'Maps in tabs, dialogs, resized, hidden and shown again.',
    icon: Icons.autorenew,
    source: 'advanced/lifecycle_page.dart',
    builder: LifecyclePage.new,
  ),
  const Example(
    category: Category.advanced,
    path: '/advanced/style-switching',
    title: 'Style switching',
    description: 'Annotations and app layers across a change of style.',
    icon: Icons.swap_horiz,
    source: 'advanced/style_switching_page.dart',
    builder: StyleSwitchingPage.new,
  ),
];

/// The examples that work on this platform.
final List<Example> supportedExamples = [
  for (final example in examples)
    if (example.supported) example,
];

/// The path of the page of [showcase].
String examplePathOf(Showcase showcase) => '/showcase/${showcase.id}';

bool _offlineSupported() => OfflineManager.isSupported;

Example _showcase(Showcase showcase, IconData icon, String file) => Example(
  category: Category.showcase,
  path: examplePathOf(showcase),
  title: showcase.title,
  description: showcase.description,
  icon: icon,
  source: 'showcase/$file',
  builder: () => ShowcasePage(showcase: showcase),
);
