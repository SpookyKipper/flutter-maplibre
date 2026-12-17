part of 'values.dart';

@JS('BigInt')
external JSBigInt _jsBigInt(JSNumber value);

@JS('Number')
external JSNumber _jsNumber(JSAny value);

/// A JS `BigInt` of [value].
JSAny _big(int value) => _jsBigInt(value.toJS);

/// The Dart int of a JS number or `BigInt`.
int _int(JSAny? value) => value.typeofEquals('bigint')
    ? _jsNumber(value!).toDartDouble.toInt()
    : (value! as JSNumber).toDartDouble.toInt();

JSObject _object(Map<String, JSAny?> members) {
  final object = JSObject();
  for (final MapEntry(:key, :value) in members.entries) {
    if (value != null) object[key] = value;
  }
  return object;
}

JSObject _union(String kind, JSAny? value) =>
    _object({'kind': kind.toJS, 'value': value});

JSFunction _encodeCameraTransitionEndCallback(
  CameraTransitionEndCallback callback,
) => ((JSAny? end) => callback(decodeCameraTransitionEnd(end))).toJS;

JSFunction _encodeWakeCallback(WakeCallback callback) =>
    (() => callback()).toJS;

JSFunction _encodeRuntimeEventCallback(RuntimeEventCallback callback) =>
    ((JSArray<JSAny?> events) => callback([
      for (final event in events.toDart) decodeRuntimeEvent(event),
    ])).toJS;

JSFunction _encodeLogCallback(LogCallback callback) =>
    ((JSAny? severity, JSAny? event, JSAny? code, JSString message) => callback(
      LogSeverity.fromRawValue(_int(severity)),
      LogEvent.fromRawValue(_int(event)),
      _int(code),
      message.toDart,
    )).toJS;

JSFunction _encodeResourceTransformCallback(
  ResourceTransformCallback callback,
) => ((JSAny? kind, JSString url, JSObject request) => callback(
  ResourceKind.fromRawValue(_int(kind)),
  url.toDart,
  ResourceTransformRequestHandle.fromJs(request),
)).toJS;

JSFunction _encodePluginSourceFetchTileCallback(
  PluginSourceFetchTileCallback callback,
) => ((JSAny? info, JSObject request) => callback(
  decodePluginTileFetchInfo(info),
  tileRequestFromJs(request),
)).toJS;

JSFunction _encodePluginSourceCancelTileCallback(
  PluginSourceCancelTileCallback callback,
) => ((JSAny? info) => callback(decodePluginTileCancelInfo(info))).toJS;

/// Decodes the `CommandCompletion` of a map command.
CommandCompletion decodeCommandCompletion(JSAny? value) {
  if (value.isUndefinedOrNull) {
    return const CommandCompletion(generation: 0, renderUpdateGeneration: 0);
  }
  final object = value! as JSObject;
  return CommandCompletion(
    generation: _int(object['generation']),
    renderUpdateGeneration: _int(object['renderUpdateGeneration']),
  );
}

/// Converts [value], a JSON value of Dart, to JS.
JSAny? encodeJson(Object? value) => value.jsify();

/// Encodes an int that the JS binding types as `bigint`.
JSAny encodeBigInt(int value) => _big(value);

/// Decodes an int that the JS binding gives as a number or `bigint`.
int decodeInt(JSAny? value) => _int(value);

@JS('JSON.stringify')
external JSString? _stringify(JSAny? value);

/// Decodes a JSON value of JS as `jsonDecode` does, with `Map<String,
/// Object?>` objects, or null when it is absent.
Object? decodeJson(JSAny? value) {
  if (value.isUndefinedOrNull) return null;
  final json = _stringify(value);
  return json == null ? null : jsonDecode(json.toDart);
}

/// [bytes] as a JS `Uint8Array`. Values hold unmodifiable views, which
/// `toJS` rejects in DDC, so the bytes are copied.
JSUint8Array encodeBytes(Uint8List bytes) => Uint8List.fromList(bytes).toJS;
