package org.maplibre.maplibre_native

/**
 * Receives the Surface changes of the map textures of one engine. Dart
 * implements it once per engine through jnigen and finds the texture by its
 * id. The calls arrive on the main thread.
 */
interface SurfaceListener {
    /**
     * The Surface of texture [textureId] is available again, for example
     * after the app returned from the background, and may be a new one. Dart
     * gives it to the session and resumes rendering.
     */
    fun onSurfaceAvailable(textureId: Long)

    /**
     * The Surface of texture [textureId] becomes invalid, so the map stops
     * presenting to it.
     */
    fun onSurfaceCleanup(textureId: Long)
}
