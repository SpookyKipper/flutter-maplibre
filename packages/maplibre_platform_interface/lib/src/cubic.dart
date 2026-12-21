import 'package:flutter/animation.dart';

/// Compares and hashes a [Cubic] by its control points, as [Cubic] compares
/// by identity, so that a curve that isn't `const` still equals the same
/// curve.
extension CubicValue on Cubic {
  /// Whether [other] has the same control points.
  bool equals(Cubic other) =>
      a == other.a && b == other.b && c == other.c && d == other.d;

  /// A hash of the control points, consistent with [equals].
  int get valueHash => Object.hash(a, b, c, d);
}
