# Architecture

- **One platform package, `maplibre_native`, implements every platform,
  web included.** One engine and one C API serve them all, so the map
  state, style controller, conversions and log are shared, and only the
  binding, the renderer and the view differ. The packages of a federated
  plugin are split so that they can have their own owners, releases and
  dependencies; ours release together, and `maplibre` depended on every
  platform package anyway. Another implementation can still replace it on
  any platform, as an app's direct dependency or with
  `MapLibrePlatform.instance`.
- **On web, `maplibre_native` runs the WebAssembly build of
  maplibre-native-ffi (`@maplibre/native-ffi` and
  `@maplibre/native-ffi-runtime-webgl` from npm).** `lib/src/mln.dart`
  exports `maplibre_native_ffi` or, on web (`dart.library.js_interop`), the
  `dart:js_interop` binding in `lib/src/web/mln/`, and `map_state.dart`
  picks the renderer of `lib/src/map_renderer.dart` or
  `lib/src/web/map_renderer.dart` the same way. The analyzer only checks
  the native side of these imports, so the web build in CI checks the
  other. The web binding keeps the names of `maplibre_native_ffi`: the value classes
  are the Dart package's own, copied, and `tool/codegen/mln_web.py` generates
  their JS conversions and the handle classes from the Dart package and the
  TypeScript declarations. The runtime loads with the first map, or earlier
  with `MapLibreMap.preload`, from jsDelivr at the exact version the binding
  was generated from.
- **On web the map draws into a canvas that an `HtmlElementView` shows, with
  `pointer-events: none`.** Flutter has no API to draw a WebGL texture of
  another context in its own frame, so the browser composites the two
  canvases; Flutter hit-tests every pointer.
- **The C API comes from the `maplibre_native_ffi` package on pub.dev
  (0.202612.5, on the mln-rs engine), whose build hook downloads the prebuilt
  C library of its release, checked against digests pinned in the package.**
  No submodule and no local C build are needed; `local_build` (see
  `build-ci.md`) points the hook at one when the C library changes.
- **`maplibre_native` pins `maplibre_native_ffi` to one exact version.** Its
  releases break the API within a caret range (0.202612.3 renamed the
  creation options to `MapCreateOptions`), which would break fresh builds of
  a published `maplibre`. Each
  new ffi release gets a `maplibre` release that bumps the pin, which also
  keeps the pub.dev score for up-to-date dependencies.
- **Off web, rendering goes only through the texture registry, never platform views.**
  This keeps Flutter composition, transforms, and overlays working.
- **Windows and Linux render through Vulkan, Android through OpenGL ES, iOS
  and macOS through Metal.** Windows and Linux share Vulkan images with
  Flutter's D3D11 and OpenGL; D3D12, the Windows fallback, needs a DXC
  runtime that apps would have to bundle. On Android, OpenGL ES runs on every device,
  while Vulkan 1.1 drivers are missing or unreliable on many older ones.
- **The backend is chosen at run time by the `GpuDeviceHandle` that each
  target creates, and apps get no option for it.** The C library carries
  every backend of its platform. Windows and Linux create a Vulkan device,
  Android an OpenGL ES device, and iOS and macOS attach without a device,
  which gives Metal. A public backend option would multiply the paths to
  test, and none of the others integrates better with Flutter's textures.
- **Dart reaches the platform plugins through ffigen (Windows, Linux, iOS,
  macOS) and jnigen (Android), never method channels.** Calls are synchronous
  and typed, with no message encoding. The Windows and Linux plugin libraries
  export one C API, whose shared functions `desktop/` implements once, and
  keep their registered instances behind a mutex. Each platform defines
  only its own functions of that header; the bindings look a symbol up on
  first call, so Dart calls only those of its platform. On Android a Kotlin
  `MaplibreNativeApi` object holds each engine's texture registry, and
  SurfaceProducer callbacks reach Dart through one `SurfaceListener` per
  engine that Dart implements as async listeners.
- **Plugin state is per engine, and every plugin call passes
  `PlatformDispatcher.instance.engineId`.** An app can run more than one
  engine in a process, such as one of a background service, and every engine
  registers its own plugin instance with its own texture registry, whose
  texture ids may repeat across engines. A texture is created and found in the
  plugin of the caller's engine, and an engine that goes away releases only
  its own textures (#677). The id maps to the plugin through public embedder
  APIs: `FlutterEngine.getEngineId()` at attach on Android, the plugin that the
  engine published (`valuePublishedByPlugin:`) on iOS and macOS, the engine's
  plugin registrar on Windows, and its texture registrar on Linux.
- **`MapRenderer` drives every platform the same way, and a `FrameTarget`
  per platform owns the texture and plugin calls.** The renderer demands a
  frame, hands each rendered one to the target on one serial GPU queue, and
  demands the next; targets attach to the map, resize, present, detach,
  and dispose the texture. Windows, Linux, iOS, and macOS share
  `RingTarget` (a ring of three images). Windows copies each frame on the
  GPU before releasing it; Linux, iOS and macOS keep it acquired while
  Flutter samples its slot (`holdsFrames`), and release it once the plugin
  reports the slot free. A resize releases the held frames first, so the
  old ring is freed.
- **The C library allocates and exports the ring (`RingTarget`, an
  `exportedRing` target): DXGI shared textures on Windows, opaque-fd Vulkan
  memory on Linux, IOSurfaces on iOS and macOS. On Android it presents to
  the Surface's `ANativeWindow`.** Plugins then only hand frames to Flutter,
  with no Vulkan, Metal or EGL rendering code. A resize is a map resize,
  after which the library hands out new images for the same slots, so Dart
  counts rings and the plugins open, import or wrap each image once per ring.
  Linux uses opaque-fd memory, not dma-buf: dma-buf needs a DRM device that
  CI, WSL2 and software rendering lack.
- **Windows and Linux render on a Vulkan device that the C library creates
  (`GpuDeviceHandle.create`) on Flutter's GPU**, which the plugin names
  through `maplibre_native_gpu_id`: the adapter LUID on Windows, the OpenGL
  device UUID on Linux. The device lives as long as the process. A map uses
  zero-copy only when its `exportKinds` holds the ring's kind; otherwise,
  and for CPU readback, an `offscreen` target on the same device reads each
  frame back.
- **One process-wide GPU device is shared by every map on Windows, Linux
  and Android, without a queue lock.** The C library serializes every
  map's submits on the device's queue. A lock is only needed if host
  code uses the queue, and none does.
- **Widgets over the map follow the frame on screen, not the latest camera.**
  Each rendered frame result carries the view it drew; when Flutter can show
  that frame, the renderer hands the frame result to the map state, which
  passes its view to the map's conversions (`pixelsForLatLngs(view:)`,
  `getLocationInfo(view:)`). `camera`, screen locations and
  `getTerrainElevation` (the height of the terrain the frame drew) come from
  it, so widget layers rebuild in the same Flutter frame as the map image.
  Camera events and `getCamera()` still report the latest camera, so `await
  moveCamera(...)` is followed by the new one. Exact on Windows. On Android
  Flutter takes the newest Surface image itself, so it can be off by a frame.
  The map takes its bounds, initial camera and style before the target
  attaches (`MapRenderer.create` `setUp`, which map creation runs once the map
  is ready), so the first frame already shows them. Events that arrive
  meanwhile wait for `MapRenderer.start()`, after `onMapCreated`. The native
  camera center is unwrapped to the visible world copy; the conversions keep
  it, while `CameraPosition` wraps the longitude into [-180, 180).
- **Dart calls the plugins on its UI thread.** Flutter's Windows and Linux
  texture registrar functions may be called from any thread. On Android the UI
  thread is the main thread, which SurfaceProducer needs, and its `JNIEnv*`
  is the one the C library gets with each Surface.
- **Every target uses the core-worker driver, with frame wakes drained on
  the Dart isolate.** Frame
  demands use `waitForUpdate`, so a demand renders only a newer map update and
  idle maps don't render, and every rendered frame is presented. The frame
  wake is a `Wake` with a Dart callback. A map's event mask holds the events the state always handles plus
  the ones whose `MapLibreMap` callback is set, and follows the widget
  (`setOptions`), so per-frame render events are only queued while
  `onRenderFrame` listens. Runtime events arrive through
  `RuntimeHandle.setEventHandler`, which the binding calls on the isolate.
  Events that arrive before the first frame demand are kept until then.
- **The renderers pace their own frame demands in Dart (`FramePacer`): the
  next demand goes out at least 0.9 frame intervals after the last frame's
  demand, at the display's refresh rate (`View.display.refreshRate`, 60 when
  unknown) or the lower `MapOptions.maxFrameRate`. On web, where the engine
  always reports 60, a demand instead waits for the browser's next
  animation frame after each rendered frame, capped only by
  `maxFrameRate`.** A demand renders as soon as the map changes, so without
  it an animation rendered as fast as the GPU could (about 4,800 frames per
  second offscreen on lavapipe), of which Flutter shows only the newest.
  Timing from the demand, not from the rendered frame, keeps the render time
  from lowering the rate; a frame that took longer than an interval may be
  followed at once, and one that waited for the map to change counts from
  when it rendered. The 0.9 keeps timer jitter from pushing every frame past
  a refresh, so the map renders up to about a tenth more frames than the
  display shows. Waits round up to whole milliseconds, as Dart timers count
  them; on Windows the Flutter engine sets the system timer to 1 ms
  (`timeBeginPeriod`), so timers are precise enough there too. mln-rs' own
  pacing (`setFramePacing`) is not used: it is unsupported on Windows and
  Linux, and on Android it follows the main thread's looper, which also
  runs Dart. A demand that waits for an update renders it at once, so
  pacing adds no latency to the first frame of a change.
- **A map sleeps while the app is hidden, and only then, and keeps its
  render session.** `MapRenderer.setAsleep` stops rendering and releases
  the target (`MapHandle.releaseTarget`), which frees the textures of an
  exported ring (Windows, Linux, iOS, macOS); an offscreen target (the CPU
  readback fallback) stays attached, as `setTarget` can't give it back, and
  so does the Android Surface (see `android.md`). The target also gives up its Flutter
  texture where the platform keeps memory for it; why that matters on iOS is
  in `apple.md`. The map keeps its style, sources, camera, loaded tiles and
  label placement, and feature and cluster queries still answer. On wake,
  `setTarget` gives it a new ring, so its first frame
  is complete at once, without the style's background or labels fading in.
  Detaching instead would end the render session and lose all of that.
  The cost: on Android, Windows and Linux a hidden map keeps the session's
  GPU memory (tile buffers, glyph and sprite atlases), where a detach freed
  it; only the ring textures go. That is accepted, as the
  woken map is complete at once and maps free their caches on a low-memory
  warning anyway. A release that fails, such as of a target that failed
  just before the app hid, and a failure while asleep detach the target,
  and the wake attaches anew; a wake whose `setTarget` fails tries one
  attach. A size change while asleep is applied on wake.
  Sleep is a wanted state that the renderer settles to on its GPU queue, so
  the last call wins however queued transitions interleave; a wake that
  fails is logged, detaches the target and leaves the renderer asleep for
  the next wake to attach it anew. Frame results that arrive asleep are
  drained and dropped, as an undrained one keeps the map from waking the
  renderer again. `paused` keeps the target and the texture, as a paused map
  can still be on screen, such as a page of a `TabBarView` during a swipe.
  So a woken map renders until its first complete frame even while paused,
  as its texture may hold no frame yet.
- **A render failure detaches the target and attaches it again.** A lost GPU device or WebGL context, or Metal work that
  the system rejects in the background, fails the target with
  `RenderResult.failed`; the renderer logs `getRenderFailure` to
  `MapLibreLog` and recovers on its GPU queue, so the map keeps its style,
  sources and camera. The first attempt comes at once, and each failure in
  a row waits twice as long, up to six (`RenderRecovery`), so a device that
  stays lost doesn't loop; a presented frame starts over. A sleep that the
  app asks for meanwhile wins. On web, a canvas that lost its WebGL context
  gets it back only once `webglcontextrestored` fires, which needs
  `webglcontextlost` to be prevented, so the renderer does both and
  attaches again on the restore.
