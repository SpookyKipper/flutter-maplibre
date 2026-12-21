# Android

- **MapLibre presents to the `ANativeWindow` of a Flutter `SurfaceProducer`'s
  Surface (an `androidWindow` target), on an OpenGL ES device that the C
  library creates once for the process, on the map's core worker.**
  This is zero-copy, works with Impeller and the ImageReader backend, and
  leaves the plugin without native code: Dart gets the window from
  `ANativeWindow_fromSurface` of `libandroid.so` with its thread's `JNIEnv*`
  (read through the JavaVM's `GetEnv`, as `package:jni` exposes neither
  publicly), releases its reference once the map took its own, and
  `initAndroid` gets the application context once. OpenGL ES, not Vulkan:
  it runs on every device, while Vulkan 1.1 drivers are missing or
  unreliable on many older ones.
- **`onSurfaceCleanup` releases the map's target and pauses frame
  demands, and `onSurfaceAvailable` gives the map the current Surface
  again and resumes.** They are a guard: `createSurfaceProducer()` gives the
  `manual` lifecycle, under which Flutter keeps the Surface while the app is
  in the background and calls neither. Flutter cleans up only a
  `resetInBackground` producer, when Android asks the app to trim memory.
  The map keeps its own reference to the window, so
  a frame in flight while Flutter destroys it finishes with
  `targetNotReady`. Both act on the target that is attached when their
  turn on the renderer's GPU queue comes. A sleeping map (see
  `architecture.md`) keeps presenting to its Surface, which Flutter keeps
  while the app is hidden: on OpenGL ES, `setTarget` with a new window
  gives the map a new renderer, which drops the label placement, so the
  woken map's labels would fade in again. A resize that makes Flutter hand out a new Surface moves
  the map there with `setTarget`; otherwise it is a `resize` of the map.
- **A target ends with `MapHandle.detachTarget()`, not `abandonTarget()`.**
  Detach runs off the UI thread and completes once no library thread
  touches the target, after which the plugin frees its texture or surface.
  Abandon blocks the UI thread on the map's tile work and GPU queue. Detach
  reports nothing about kept objects; a Vulkan swapchain is kept only when
  the process exits or its queue fails to drain.
- **HTTP follows the app's network security config (0.202610.3), so
  cleartext needs the app's permission.** The example permits it for
  127.0.0.1 and localhost in its debug source set only, for the local test
  server of the integration tests.
- **The plugin ships no TLS verifier code.** The C library embeds the dex of
  its rustls-platform-verifier helper and loads it in `mln_android_init`, so
  the APK needs no Java classes or keep rules for it.
- **Each engine has one `SurfaceListener`, whose calls carry the texture
  id, and Dart finds the texture's callbacks in a map that
  `disposeTexture` removes them from.** jnigen keeps each implementation,
  with its receive port, in a static map until the Java VM collects its
  proxy, which may be never. One listener for the isolate's lifetime leaves
  nothing behind per map, and a late callback of a disposed or replaced
  texture finds no entry. A listener that holds map state would keep the map
  alive (#706), so none does. Kotlin clears a producer's callback before
  releasing it, and an engine's listener when it detaches.
