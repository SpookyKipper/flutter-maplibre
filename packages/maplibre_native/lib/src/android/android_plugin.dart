import 'dart:ffi';

import 'package:jni/jni.dart';
import 'package:maplibre_native/src/android/bindings.g.dart';
import 'package:maplibre_native/src/engine.dart';
import 'package:maplibre_native_ffi/maplibre_native_ffi.dart';

/// What the Surface changes of a texture call, as
/// [AndroidPlugin.createSurfaceTexture] takes them.
typedef _SurfaceCallbacks = ({
  void Function() onSurfaceAvailable,
  void Function() onSurfaceCleanup,
});

final DynamicLibrary _android = DynamicLibrary.open('libandroid.so');

/// `ANativeWindow_fromSurface` of the NDK.
final Pointer<Void> Function(Pointer<Void>, Pointer<Void>) _windowFromSurface =
    _android.lookupFunction<
      Pointer<Void> Function(Pointer<Void>, Pointer<Void>),
      Pointer<Void> Function(Pointer<Void>, Pointer<Void>)
    >('ANativeWindow_fromSurface');

/// `ANativeWindow_release` of the NDK.
final void Function(Pointer<Void>) _releaseWindow = _android
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'ANativeWindow_release',
    );

/// The maplibre_native Android plugin, called through the jnigen bindings to
/// its Kotlin `MaplibreNativeApi`.
final class AndroidPlugin {
  AndroidPlugin._();

  static var _initialized = false;

  /// Hands the C library the Java VM and the app context once, before its
  /// first use.
  static void initialize() {
    if (_initialized) return;
    final context = MaplibreNativeApi.applicationContext();
    try {
      initAndroid(jniEnv, _pointer(context));
    } finally {
      context.release();
    }
    _initialized = true;
  }

  /// The `jobject` of [object], for the C library, which takes its own
  /// reference where it keeps one. `package:jni` has no public accessor for
  /// it.
  static NativePointer _pointer(JObject object) =>
      // ignore: invalid_use_of_internal_member
      NativePointer(object.reference.pointer.address);

  /// The `JNIEnv*` of the calling thread, which `package:jni` attached to
  /// the Java VM before its first call. JNI's invocation interface puts
  /// `GetEnv` at index 6 of the VM's function table. `package:jni` has no
  /// public accessor for it.
  static NativePointer get jniEnv => using((arena) {
    final vm = arena<Pointer<Void>>();
    // ignore: invalid_use_of_internal_member
    if (Jni.env.GetJavaVM(vm.cast()) != 0) {
      throw StateError('JNI has no Java VM.');
    }
    final getEnv = vm.value
        .cast<
          Pointer<
            Pointer<
              NativeFunction<
                Int32 Function(Pointer<Void>, Pointer<Pointer<Void>>, Int32)
              >
            >
          >
        >()
        .value[6]
        .asFunction<int Function(Pointer<Void>, Pointer<Pointer<Void>>, int)>();
    final env = arena<Pointer<Void>>();
    const jniVersion1_6 = 0x00010006;
    if (getEnv(vm.value, env, jniVersion1_6) != 0) {
      throw StateError('This thread is not attached to the Java VM.');
    }
    return NativePointer(env.value.address);
  });

  /// The Surface callbacks of each live texture of this engine, by texture
  /// id, until [disposeTexture] removes them.
  static final _surfaceCallbacks = <int, _SurfaceCallbacks>{};

  /// The engine's one listener, which finds a texture's callbacks in
  /// [_surfaceCallbacks]. jnigen keeps an implementation, with its receive
  /// port, until the Java VM collects its proxy, so one that lives as long as
  /// the isolate leaves nothing behind per texture.
  static SurfaceListener? _listener;

  /// Sets the engine's listener once per isolate. A hot restart's new isolate
  /// replaces the listener of the old one.
  static void _listen() {
    if (_listener != null) return;
    final listener = SurfaceListener.implement(
      $SurfaceListener(
        onSurfaceAvailable: (textureId) =>
            _surfaceCallbacks[textureId]?.onSurfaceAvailable(),
        onSurfaceAvailable$async: true,
        onSurfaceCleanup: (textureId) =>
            _surfaceCallbacks[textureId]?.onSurfaceCleanup(),
        onSurfaceCleanup$async: true,
      ),
    );
    try {
      MaplibreNativeApi.setSurfaceListener(engineId, listener);
    } catch (_) {
      listener.release();
      rethrow;
    }
    _listener = listener;
  }

  /// Creates a SurfaceProducer texture of [width] x [height] pixels and
  /// returns its texture id.
  ///
  /// [onSurfaceAvailable] runs when the Surface is back after
  /// [onSurfaceCleanup] took it away, maybe as a new one. Both run
  /// asynchronously on the isolate, and not after [disposeTexture].
  static int createSurfaceTexture(
    int width,
    int height, {
    required void Function() onSurfaceAvailable,
    required void Function() onSurfaceCleanup,
  }) {
    _listen();
    final textureId = MaplibreNativeApi.createSurfaceTexture(
      engineId,
      width,
      height,
    );
    _surfaceCallbacks[textureId] = (
      onSurfaceAvailable: onSurfaceAvailable,
      onSurfaceCleanup: onSurfaceCleanup,
    );
    return textureId;
  }

  /// Runs [use] with the `ANativeWindow*` of a texture's current Surface,
  /// and releases the window and the Surface after. The C library takes its
  /// own reference to the window.
  static T withWindow<T>(int textureId, T Function(NativePointer window) use) {
    final surface = MaplibreNativeApi.surface(engineId, textureId);
    try {
      final window = _windowFromSurface(
        Pointer.fromAddress(jniEnv.address),
        Pointer.fromAddress(_pointer(surface).address),
      );
      if (window == nullptr) {
        throw StateError('The Surface has no native window.');
      }
      try {
        return use(NativePointer(window.address));
      } finally {
        _releaseWindow(window);
      }
    } finally {
      surface.release();
    }
  }

  /// Sizes a texture's buffers. Returns whether Flutter handed out a new
  /// Surface for them.
  static bool resizeSurfaceTexture(int textureId, int width, int height) =>
      MaplibreNativeApi.resizeSurfaceTexture(
        engineId,
        textureId,
        width,
        height,
      );

  /// Releases a texture. Its Surface callbacks run no more after this.
  static void disposeTexture(int textureId) {
    _surfaceCallbacks.remove(textureId);
    MaplibreNativeApi.disposeTexture(engineId, textureId);
  }
}
