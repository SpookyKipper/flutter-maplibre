# User location

- **User location is a `MapChild`, `UserLocationLayer`, fed by a
  `Stream<UserLocation>`; there is no `PermissionManager`.** Tracking runs in
  Dart over `animateCamera`, and its `MapChild.onCameraMoveStart` stops it
  when a gesture moves the map. `trackingAlignment` becomes the camera `focus`
  of each follow: mln-rs draws the center at the focus even on a pitched,
  turned map, tilts around it and keeps it at the same fraction of the visible
  area when the map resizes, which a center offset in Dart would not. The
  focus stays when tracking stops: restoring it then would move the view under
  the user's gesture. The focus from before the first alignment comes back
  once the alignment is null again, so null means the app's focus. Permissions
  are left to `geolocator` or `permission_handler`; `maplibre_geolocator`
  adapts `geolocator` positions.
- **`maplibre_geolocator` drops a heading of 0 at speed 0.** `geolocator`
  reports a missing heading (the course, which a device at rest has none
  of) as 0 on Windows, Linux, web and Android, so a resting device would
  point the cone north. A real course of exactly 0 comes with a speed, and
  iOS reports a missing one as negative.
- **The user location is drawn with style layers, styled by a
  `UserLocationStyle` (user decision on #689: one `style` object in the
  Flutter convention, no choice of renderer).** Style layers draw in the
  map's own frame, where a widget can be a frame off; the accuracy
  circle (`circle-pitch-alignment/scale: map`) and the heading
  (`icon-pitch-alignment: map`) also lie flat on a tilted map. The Android
  SDK's default `LocationComponent` renderer uses a GeoJSON source and style
  layers too. The layers are `MapChild.layers`, so they stay on every style;
  each is a private type of its own, so that the generated ids match them
  again on every fix, and the `MapChild` gets the same instances while nothing
  changed. The layer doesn't depend on `CameraPosition.of`, so it doesn't
  rebuild while the camera moves. Each fix writes the one-feature sources
  once; nothing changes per frame, so the dot jumps from fix to fix as in
  gl-js. The accuracy radius is an exponential zoom interpolation of meters
  over 512 px tiles at the fix's latitude. The heading cone is a PNG drawn
  once per color at pixel ratio 3 and scaled by `radius / 8`.
