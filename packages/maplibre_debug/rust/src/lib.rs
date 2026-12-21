//! The debug overlay plugins of mln-rs as one plugin module, which
//! `package:maplibre_debug` loads into the map's registry.

use mln_plugin::Result;
use mln_plugin_c::PluginRegistrar;

fn register(registrar: &mut PluginRegistrar<'_>) -> Result<()> {
    mln_debug_overlays::register(registrar)
}

mln_plugin_c::export_plugin!(maplibre_debug_entry, register);
