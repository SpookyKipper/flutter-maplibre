import 'package:maplibre/maplibre.dart';
import 'package:maplibre_example/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// Expressions that more than one example uses.
abstract final class ExampleExpressions {
  /// The color of a building by its `render_height` in meters, in the
  /// colors of the brand.
  static final Expression<Color> buildingColorByHeight = .interpolate(
    const .linear(),
    .coalesce([.get('render_height').asNumber(), const .literal(0)]),
    {
      0: const .literal(Color(0xFFE8EFFA)),
      15: const .literal(Brand.lightBlue),
      60: const .literal(Color(0xFF5B8EDB)),
      150: const .literal(Brand.blue),
      300: const .literal(Color(0xFFF2B33D)),
    },
  );
}
