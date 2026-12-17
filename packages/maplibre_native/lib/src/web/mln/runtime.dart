/// A `dart:js_interop` binding of `@maplibre/native-ffi`, the browser build of
/// maplibre-native-ffi, under the names of the `maplibre_native_ffi` package.
///
/// The handle classes in `runtime.g.dart` are generated from the Dart
/// package's operations and the TypeScript declarations; this file holds the
/// module loading, errors and the members that the generator leaves out.
library;

import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:maplibre_native/src/web/mln/stubs.dart';
import 'package:maplibre_native/src/web/mln/values.dart';
import 'package:web/web.dart' as web;

export 'package:maplibre_native/src/web/mln/stubs.dart' show NativePointer;
export 'package:maplibre_native/src/web/mln/values.dart';

part 'runtime.g.dart';

JSObject? _module;

/// The loaded `@maplibre/native-ffi` browser module.
JSObject get mlnModule =>
    _module ?? (throw StateError('maplibre-native-ffi is not loaded'));

/// Whether [loadMlnModule] has finished.
bool get isMlnModuleLoaded => _module != null;

/// Imports the ES module at [bindingUrl] (`@maplibre/native-ffi`'s
/// `dist/browser.mjs`) and loads the runtime at [runtimeUrl] (the
/// `maplibre_native_ffi.js` of a `@maplibre/native-ffi-runtime-*` package).
Future<void> loadMlnModule(String bindingUrl, String runtimeUrl) async {
  if (_module != null) return;
  final module = await importModule(bindingUrl.toJS).toDart;
  await _await(module.callMethod('loadModule'.toJS, runtimeUrl.toJS));
  _module = module;
}

/// The error of a failed call, as `maplibre_native_ffi` throws it.
class MaplibreException implements Exception {
  /// Creates an error with [status] and [diagnostic].
  const MaplibreException(this.status, this.diagnostic, {this.generation = 0});

  /// The status of the failed call.
  final Status status;

  /// The diagnostic message, which may be empty.
  final String diagnostic;

  /// The map snapshot generation that a failed map command published.
  final int generation;

  @override
  String toString() => diagnostic.isEmpty ? '$status' : '$status: $diagnostic';
}

/// The generations that a command published.
final class CommandCompletion {
  /// Creates a completion.
  const CommandCompletion({
    required this.generation,
    required this.renderUpdateGeneration,
  });

  /// The map snapshot generation that a map command published.
  final int generation;

  /// The first map render update that includes the command.
  final int renderUpdateGeneration;
}

Never _rethrow(Object error, StackTrace stack) {
  final js = error as JSAny?;
  if (js.isA<JSObject>() && (js! as JSObject).has('status')) {
    final error = js as JSObject;
    throw MaplibreException(
      Status.fromRawValue(decodeInt(error['status'])),
      (error['diagnostic'] as JSString?)?.toDart ?? '',
      generation: error.has('generation') ? decodeInt(error['generation']) : 0,
    );
  }
  Error.throwWithStackTrace(error, stack);
}

JSAny? _call(JSObject target, String method, List<JSAny?> args) {
  try {
    return target.callMethodVarArgs(method.toJS, args);
  } on Object catch (error, stack) {
    _rethrow(error, stack);
  }
}

Future<JSAny?> _await(JSAny? promise) async {
  try {
    return await (promise! as JSPromise<JSAny?>).toDart;
  } on Object catch (error, stack) {
    _rethrow(error, stack);
  }
}

/// Creates a runtime, as `RuntimeHandle.create` does.
RuntimeHandle createRuntime({RuntimeOptions? options}) {
  final runtimeClass = mlnModule['RuntimeHandle']! as JSObject;
  return RuntimeHandle._(
    _call(runtimeClass, 'create', [
          if (options != null) encodeRuntimeOptions(options),
        ])!
        as JSObject,
  );
}

/// The handle of [object] in the runtime's object table (`WebObject`), as a
/// `NativePointer` for a `WebCanvasTarget`. Close the returned handle once
/// the call that takes it returns.
({NativePointer pointer, void Function() close}) webObjectOf(JSObject object) {
  final webObjectClass = mlnModule['WebObject']! as JSObject;
  final webObject = _call(webObjectClass, 'of', [object])! as JSObject;
  return (
    pointer: NativePointer(decodeInt(webObject['handle'])),
    close: () => _call(webObject, 'close', []),
  );
}

/// Sets the log callback of the library, or clears it without [handler].
void setLogCallback({LogHandler? handler}) => _call(
  mlnModule,
  'setLogCallback',
  [if (handler != null) encodeLogHandler(handler)],
);

/// Reads whether the library may use the network, and how it decides.
NetworkState getNetworkState() =>
    decodeNetworkState(_call(mlnModule, 'getNetworkState', []));

/// Sets how the library decides whether it may use the network.
void setNetworkMode(NetworkMode mode) =>
    _call(mlnModule, 'setNetworkMode', [mode.rawValue.toJS]);

/// A GPU device; on the web the runtime creates its own.
final class GpuDeviceHandle {
  GpuDeviceHandle._(this.js);

  /// The JS handle.
  final JSObject js;
}

/// A frame acquired from a map; not used on the web.
final class AcquiredFrameHandle {
  AcquiredFrameHandle._(this.js);

  /// The JS handle.
  final JSObject js;
}

/// A tile request of a plugin source; not used on the web.
final class TileRequestHandle {}

/// A registry of plugin sources; not used on the web.
final class RegistryHandle {}

/// A request that a resource provider answers.
final class ResourceRequestHandle {
  /// Wraps the JS handle of a request.
  ResourceRequestHandle.fromJs(this.js);

  /// The JS handle.
  final JSObject js;

  /// Whether the request is answered or disposed of.
  bool get isClosed => (js['isClosed']! as JSBoolean).toDart;

  /// Answers the request.
  void complete(ResourceResponse response) =>
      _call(js, 'complete', [encodeResourceResponse(response)]);

  /// Whether the library cancelled the request.
  bool isCancelled() => (_call(js, 'isCancelled', [])! as JSBoolean).toDart;

  /// Calls [handler] when the library cancels the request, or returns true
  /// without calling it if the library cancelled it already.
  bool setCancelCallback(ResourceRequestCancelHandler handler) =>
      (_call(js, 'setCancelCallback', [
                encodeResourceRequestCancelHandler(handler),
              ])!
              as JSBoolean)
          .toDart;

  /// Disposes of the request, which fails it without an answer.
  void dispose() => _call(js, 'dispose', []);
}

/// A request that a resource transform answers with the changes to make.
final class ResourceTransformRequestHandle {
  /// Wraps the JS handle of a request.
  ResourceTransformRequestHandle.fromJs(this.js);

  /// The JS handle.
  final JSObject js;

  /// Answers the request with the changes to make to it, or sends it as it
  /// is without [response].
  void complete({ResourceTransformResponse? response}) => _call(
    js,
    'complete',
    [if (response != null) encodeResourceTransformResponse(response)],
  );

  /// Fails the request without sending it.
  void fail(ResourceTransformError error) =>
      _call(js, 'fail', [encodeResourceTransformError(error)]);

  /// Disposes of the request, which fails it without an answer.
  void dispose() => _call(js, 'dispose', []);
}

/// Whether a runtime is released.
extension RuntimeHandleClosed on RuntimeHandle {
  /// Whether a release has ended the runtime.
  bool get isClosed => (js['isClosed']! as JSBoolean).toDart;
}

/// The asynchronous readiness of a map.
extension MapHandleReady on MapHandle {
  /// Completes once the map can render.
  Future<void> get ready => _await(js['ready']);
}

/// Keeps `package:web` in the import graph for the canvas types.
typedef HtmlCanvas = web.HTMLCanvasElement;
