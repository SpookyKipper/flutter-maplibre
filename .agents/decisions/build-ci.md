# Build and CI

- **A local C build is named in the root `pubspec.yaml` as
  `hooks.user_defines.maplibre_native_ffi.local_build`, a maplibre-native-ffi
  CMake build root.** The hook takes `<preset>/install` under it for each
  target, so one setting serves every platform and Android ABI.
- **ffigen, jnigen and the style layer generator run from `tool/codegen`, a
  package outside the workspace.** The generators need newer native-asset
  packages than the binding allows. The style layer generator uses the style spec
  that mln-rs builds from in the `maplibre_native_ffi` version that
  `maplibre_native` pins, so the API offers exactly what the engine renders.
  It looks up the mln-rs commit of that ffi release and downloads its
  `tools/style-codegen/v8.json`; the spec isn't committed. A test of
  `maplibre_native` fails when the generated files name another ffi
  version. Outside the workspace, the binding's build hook doesn't run
  during code generation. jnigen uses the example app's Gradle classpath.
  The Kotlin API takes and returns only Android types (`Context`,
  `Surface`), which jnigen binds as stubs, so classes compiled against any
  `android.jar` give the same bindings.
- **`package:jni` is also an FFI plugin on Windows and Linux.** It builds
  there but stays unused.
- **CI builds and tests against the published C library.** No job builds it
  from source.
- **`llms.txt` and `llms-full.txt` are generated in the site build, not
  committed.** Zensical has no plugin for them, and generated files can't
  fall behind the pages.
- **CI has no build-only jobs for platforms the integration tests run on.**
  Each integration test job builds the example app for its platform. Only
  the web wasm build has its own job, as the tests run the JavaScript build.
  It lives in `docs.yml` with the minimum and the latest stable SDK, and
  the stable build is the demo, so previews don't wait for `ci.yml`.
- **Plugin packages, such as `maplibre_geolocator`, are published from
  their own tag `{package}-v{version}` by `publish-plugin.yml`.** They have
  versions of their own and depend on a released `maplibre`, so they can't
  ship with the `v{version}` tag of the core packages in `publish.yml`. A
  plugin is listed in `_pluginPackages` of `tool/check-release.dart`, and
  its pub.dev admin settings take the tag pattern
  `{package}-v{{version}}`.
- **Engine plugin packages, such as `maplibre_debug`, build their
  Rust crate in the app's build with `native_toolchain_rust` from their
  `hook/build.dart`, and only if rustup is installed; no plugin binary is
  prebuilt or published.** Without rustup, or when the build fails, the hook
  bundles nothing, so the app still builds and the plugin reports
  `isAvailable` false. Flutter shows a hook's output only when the hook
  fails, so the package docs say this instead of a build message. GitHub
  runners have rustup, and the native integration test jobs pass
  `--dart-define=REQUIRE_PLUGINS=true`, so a plugin that stops building
  fails the plugin test instead of skipping it. The crate pins the mln-rs
  revision of the pinned `maplibre_native_ffi` (a plugin built against
  another revision can fail to load), so raising `maplibre_native_ffi`
  raises the `rev` in each plugin's `Cargo.toml` and its `Cargo.lock`. `rust-toolchain.toml` pins the Rust version and
  lists every target, which `native_toolchain_rust` requires.
- **Every workflow job runs with an explicit `permissions` block that grants
  only what it needs, at the top of the workflow or on the job.** The default
  `GITHUB_TOKEN` can write to the repository, and CodeQL flags workflows
  without the block. Each scope beyond `contents: read` gets a comment
  saying why.
- **Pull requests get a preview of the website and demo on Cloudflare Pages
  (`pr-<N>.flutter-maplibre.pages.dev`), deployed by `preview.yml` with
  Direct Upload.** `docs.yml` builds both and uploads them as artifacts;
  `preview.yml` runs from main on `workflow_run`, so forks get previews too.
  A pull request can change `docs.yml`, so its artifacts are untrusted:
  `preview.yml` never runs pull request code next to the Cloudflare token of
  the `cloudflare-pages` environment, deletes `_worker.js` and the routing
  files so only static files go live, checks that the pull request number
  from the artifact names a pull request at the built commit, and pins its
  actions to commits. The Cloudflare Git integration isn't used: it needs
  the Cloudflare GitHub app on the organization and skips forks. The site
  itself stays on GitHub Pages.
