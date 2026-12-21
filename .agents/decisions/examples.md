# Example app

- **`examples` is one Material app (`material_ui`) on `go_router`, in the
  MapLibre brand (primary `#285DAA`, accent `#95BEFA`, dark background
  `#111725`, Alata headings, the logos of maplibre.org/brand-assets).** The
  packages have no Material dependency; the app may. forui and shadcn_ui
  were left out: they need newer Flutter versions than the workspace's
  minimum and break their API about monthly.
- **`lib/app/examples.dart` is the one catalog of pages: the menu, the
  routes, the kiosk and the tests read it.** Each `Example` has a
  category, a path `/<category>/<page>`, a title, a one-line description,
  an icon and its source file under `lib/example/<category>/`. Categories
  start with the showcases and end with the edge cases (`Category` in
  `lib/app/catalog.dart`). A page that a platform lacks sets `isSupported`
  and leaves the menu there.
- **Old routes keep working: `legacyPaths` in `lib/app/router.dart`
  redirects them**, because the docs site, issues and bookmarks link them.
- **Every page is an `ExampleScaffold`: the map, plus a panel with the
  description, the page's `info`, its `options` and a link to its source.**
  The side menu is permanent from 840 dp, a drawer below; the panel is
  permanent from 1200 dp, an overlay below (a bottom sheet below 600 dp).
- **Pages use keyless data**: OpenFreeMap styles, Mapterhorn satellite
  imagery and terrain, and the GeoJSON assets of the gl-js docs
  (`lib/shared/data.dart`), and pages take every URL, font and source of
  them from `ExampleData` instead of writing it again; an expression that
  two pages share goes to `lib/shared/expressions.dart`, so that no page
  imports another. The glyphs of OpenFreeMap, which every style uses, hold
  only `Noto Sans Regular`. Style layers are created in `onStyleLoaded`,
  never as top-level values, because a layer object belongs to one map.
- **Each example shows a place of its own** (user decision), so that the
  pages show the variety of the world; Lake Constance appears on one page
  at most.
- **Showcases are `Showcase`s of scenes (`lib/shared/showcase.dart`): one
  map widget that animates to the camera of each scene.** A showcase page
  lists its scenes to pick from; only the kiosk plays them as a tour
  (user decision). The kiosk is the home page `/` beside the menu, and
  `/kiosk` shows it alone. It plays the `kioskShowcases` in a loop, pauses
  on any input (`SceneInputListener`: every pointer move and key counts, so
  a long drag is never taken over) and plays on after an idle time
  (`?showcase=`, `?idle=` seconds, `?captions=false`, `?embedded=true`).
  The docs home page embeds `/kiosk?embedded=true` in an iframe: embedded,
  the maps take cooperative gestures, so that the page still scrolls over
  them.
- **Screenshots come from the example app and show maps only** (user
  decision): no menu or panel, few and good rather than many, 1200 px wide
  JPEGs in `website/assets/images/`. The README and the dartdoc (also the
  style layer classes, through `_screenshots` of `tool/codegen/style_layers.dart`)
  link them on raw.githubusercontent.com pinned to the commit that added
  them, never to a branch, so that the links don't break. Every link names
  the same full commit; `tool/check-release.dart` fails on another ref, a
  second commit or a file that isn't in it.
- **The README opens with the banner `social-preview.jpg`** (user
  decision), the GitHub social preview image, which shows the globe, 3D
  terrain and 3D buildings together; the screenshots follow in the preview
  grid.
- **Docs pages embed example pages with `?embedded=true`** (user decision):
  the page shows its map without the menu and the header, below a slim bar
  with the title and buttons for the info panel and for the page in the
  demo, so that the bar covers none of the page. The map takes pointers only
  after a click ("Click to use the map") until the mouse leaves it, because
  Flutter web in an iframe lets the docs page scroll only while no widget
  registers the wheel; pages keep their own `MapOptions`. The iframes have
  the class `ml-demo` and link the demo relatively, like every link of the
  site.
- **The example app has no smoke test of its pages (user decision).**
  `test/app_test.dart` checks the catalog, the redirects, the responsive
  and the embedded shell and the `ScenePlayer`; the integration tests use their own
  `TestMap` and never import pages.
