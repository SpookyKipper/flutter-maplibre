import 'dart:math';

import 'package:maplibre_example/app/theme.dart';
import 'package:material_ui/material_ui.dart';

/// A night sky of stars, e.g. behind a globe.
class Starfield extends StatelessWidget {
  const Starfield({super.key});

  @override
  Widget build(BuildContext context) => const ColoredBox(
    color: Brand.darkBackground,
    child: CustomPaint(painter: _StarPainter(), size: Size.infinite),
  );
}

class _StarPainter extends CustomPainter {
  const _StarPainter();

  /// Stars per million square logical pixels.
  static const _density = 450;

  @override
  void paint(Canvas canvas, Size size) {
    // The same stars on every paint, so that they don't flicker.
    final random = Random(7);
    final count = (size.width * size.height / 1e6 * _density).round();
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final position = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height,
      );
      // Most stars are faint and small, a few bright.
      final brightness = pow(random.nextDouble(), 3).toDouble();
      paint.color = Color.lerp(
        const Color(0xFFBFD3F5),
        const Color(0xFFFFF4E0),
        random.nextDouble(),
      )!.withValues(alpha: 0.25 + 0.75 * brightness);
      canvas.drawCircle(position, 0.4 + 1.1 * brightness, paint);
    }
  }

  @override
  bool shouldRepaint(_StarPainter oldDelegate) => false;
}
