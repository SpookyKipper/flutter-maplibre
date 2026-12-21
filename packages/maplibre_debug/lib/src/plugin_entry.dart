import 'dart:ffi';

/// The entry function of the plugin library that the build hook builds
/// from `rust/`, as `export_plugin!` of `mln-rs-plugin-c` exports it. Its
/// real signature doesn't matter: only its address is taken.
@Native<Void Function()>(symbol: 'maplibre_debug_entry')
external void _entry();

/// The address of the entry function, or null if the app was built
/// without the plugin library.
int? pluginEntryPoint() {
  try {
    return Native.addressOf<NativeFunction<Void Function()>>(_entry).address;
  } on Object {
    // The build hook found no rustup or the build failed, so the asset is
    // missing.
    return null;
  }
}
