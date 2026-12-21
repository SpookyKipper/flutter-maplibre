# Tests

- **One Flutter app, `examples`, runs the integration tests.** Its platform
  folders are already set up for the C library (arm64 iOS simulators only, the macOS
  network entitlement, Swift Package Manager), so a second app would only
  duplicate them. The packages have no example apps. `all_test.dart` runs
  the suite in one launch, as each launch builds and starts the app.
- **Unit tests cover what needs no platform** (models, annotation layers,
  the UI widgets against a mocked `MapController`, the gesture recognizer).
  Integration tests cover what each platform implements: rendering,
  camera, projection, style, queries, gestures.
- **Integration tests wait for what they assert.** Map commands and runtime
  events are asynchronous and screen locations follow the frame on screen,
  so the `TestMap` helpers pump until an event, a camera, a shown frame or a
  feature query matches, with a timeout, instead of fixed delays. Styles are
  inline JSON or assets; only tests named "(network)" load remote styles,
  and wait longer for them (`networkTimeout`). The first map of an app
  launch waits up to a minute in each step (created, style loaded, first
  frame), as it also starts the runtime and the GPU device, which on the
  CI simulator sometimes takes longer than the default 15 seconds.
- **CI runs the integration tests on every platform, rendering in software**
  (SwiftShader in the Android emulator, lavapipe on Linux and Windows, the
  macOS VMs' paravirtualized Metal), and uploads their coverage per
  platform. On Windows the map then falls back to CPU readback. The web
  unit tests start Chrome with SwiftShader WebGL themselves, because
  Flutter 3.47 starts headless Chrome without it and so without WebGL2,
  where `MapSnapshotter` can't render. The iOS
  run goes through `.github/scripts/watchdog.sh`, which stops it after 10
  minutes without output and reports the stall as annotations, because the
  job log needs a sign-in and annotations don't. flutter test sometimes
  never attaches to the app on the CI simulator (Flutter 3.47.7 and 3.47.8;
  the app logs its VM service and waits, no MapLibre thread exists), so the
  watchdog stops a run once the VM service has listened for two minutes
  without a test starting, and CI starts it again, up to three times. The
  Windows runner runs elevated, and an elevated Vulkan loader ignores
  `VK_DRIVER_FILES`, so CI registers lavapipe in the registry.
- **`MapGestureDetector` is unit tested against a recording
  `MapGestureTarget` that answers with made-up recognizer results**
  (`maplibre_native/test`), and the shared state's events against the
  `TestGestureDetector` of `maplibre_platform_interface/test/shared`, which
  keeps the contract of `MapGestureHandlers`. `gesture_recognizer_test.dart`
  drives the detector with the real recognizer of the pinned ffi, without
  rendering, on a clock the test moves: double taps, deferred drags and the
  claim against a scroll view, so that an ffi bump that changes them fails
  there. `examples/integration_test/gestures_test.dart` checks each
  platform's camera end to end. The recognizer stamps pointer events with
  its own real-time clock, so a test that flings spaces its moves with a
  busy wait instead of pumping frames, which on a slow runner take longer
  than the 40 ms the recognizer reads as a stop.
- **`linux/test/gl_texture_test.cc` checks the Linux zero-copy path without
  Flutter**, against stand-ins for the few Flutter functions the plugin
  calls: the GPU IDs from the EGL probe of a real window, a Vulkan device on
  its UUID that the plugin adopts as it adopts the library's, and exported
  images that `populate` imports and returns in an EGL
  context that shares nothing with GDK's, as Flutter's, also across a resize
  and the disposal of a texture. It checks which slots are in use. It passes on Mesa's lavapipe and
  llvmpipe, which share memory, so it runs without a GPU.
- **Projection integration tests run at zoom 4.** At the minimum zoom of a
  wide desktop window the world is narrower than the window, and screen
  corners wrap to the neighbouring world copy.
- **`memory_test.dart` keeps weak references to the states of disposed
  maps and forces full garbage collections until they are cleared.** Leaks
  through native callbacks (#706) show only in a running app's heap. Weak
  references and `reachabilityBarrier` work on every native platform and in
  release; the app's VM service doesn't, as the tool's DDS takes it over
  and runs on the host, out of a device's reach. The VM service only adds
  the retaining paths to a failure, where it is reachable. The maps are
  shown and disposed in a function of their own, since a variable of the
  test body keeps the last map alive. The web can't force a collection and
  skips it.
