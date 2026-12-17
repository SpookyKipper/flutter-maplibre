import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Use the [TranslucentPointer] to allow the [child] widget to receive gestures
/// as well as the widgets behind.
///
/// This widget is inspired by the
/// [transparent_pointer](https://pub.dev/packages/transparent_pointer) package.
class TranslucentPointer extends SingleChildRenderObjectWidget {
  /// Create a new [TranslucentPointer] widget.
  const TranslucentPointer({required super.child, super.key});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _TranslucentPointerRender();
}

class _TranslucentPointerRender extends RenderProxyBox {
  _TranslucentPointerRender() : super(null);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) => false;
}

/// Use the [SharedPointer] to let the [child] widget take gestures, while
/// the widgets behind it, such as the map, take them as well: a tap goes to
/// the [child], and a drag that starts on it still pans the map.
class SharedPointer extends SingleChildRenderObjectWidget {
  /// Create a new [SharedPointer] widget.
  const SharedPointer({required super.child, super.key});

  @override
  RenderProxyBox createRenderObject(BuildContext context) =>
      _SharedPointerRender();
}

class _SharedPointerRender extends RenderProxyBox {
  _SharedPointerRender() : super(null);

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    super.hitTest(result, position: position);
    return false;
  }
}
