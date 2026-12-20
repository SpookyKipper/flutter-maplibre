import 'dart:math';

import 'package:flutter/widgets.dart';

/// A round button that the map controls share, drawn without any design
/// library.
@immutable
class MapButton extends StatelessWidget {
  /// Creates a round map button.
  const MapButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.size = 48,
    this.iconSize = 24,
    this.backgroundColor = defaultBackgroundColor,
    this.iconColor = defaultIconColor,
    this.active = false,
    super.key,
  });

  /// The icon on the button.
  final MapButtonIcon icon;

  /// The semantic label of the button.
  final String label;

  /// Called when the button is tapped.
  final VoidCallback onPressed;

  /// The diameter of the button.
  final double size;

  /// The size of the icon.
  final double iconSize;

  /// The background color of the button.
  final Color backgroundColor;

  /// The color of the icon.
  final Color iconColor;

  /// Whether the button shows a state that is on, such as a globe: it then
  /// swaps its background and icon colors.
  final bool active;

  /// The default background color of the map controls.
  static const defaultBackgroundColor = Color(0xFFFFFFFF);

  /// The default icon color of the map controls.
  static const defaultIconColor = Color(0xFF333333);

  @override
  Widget build(BuildContext context) {
    final background = active ? iconColor : backgroundColor;
    final foreground = active ? backgroundColor : iconColor;
    return MapTapTarget(
      label: label,
      onPressed: onPressed,
      toggled: active,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: background,
          shape: BoxShape.circle,
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: CustomPaint(
          size: Size.square(iconSize),
          painter: MapButtonIconPainter(
            icon,
            color: foreground,
            backgroundColor: background,
          ),
        ),
      ),
    );
  }
}

/// Makes [child] a button for pointers, keyboards and screen readers.
@immutable
class MapTapTarget extends StatelessWidget {
  /// Creates a button around [child].
  const MapTapTarget({
    required this.label,
    required this.onPressed,
    required this.child,
    this.toggled,
    super.key,
  });

  /// Whether a toggle button is on, or null for a plain button.
  final bool? toggled;

  /// The semantic label of the button.
  final String label;

  /// Called on a tap, or when the focused button is activated by a key.
  final VoidCallback onPressed;

  /// The content of the button.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: toggled,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onPressed();
              return null;
            },
          ),
        },
        child: GestureDetector(
          onTap: onPressed,
          behavior: HitTestBehavior.opaque,
          child: child,
        ),
      ),
    );
  }
}

/// The icons that [MapButton] can draw.
enum MapButtonIcon {
  /// A plus sign.
  zoomIn,

  /// A minus sign.
  zoomOut,

  /// A crosshair without a center dot: the location is not tracked.
  locationOff,

  /// A crosshair with a center dot: the location is tracked.
  location,

  /// A compass needle: the location and heading are tracked.
  locationAndHeading,

  /// An "i" in a circle.
  info,

  /// Four corners pointing out: show the map on the whole screen.
  fullscreen,

  /// Four corners pointing in: leave the whole screen.
  fullscreenExit,

  /// A globe with a meridian and the equator.
  globe,

  /// Mountains.
  terrain,
}

/// Paints a [MapButtonIcon] in a square of the canvas size.
class MapButtonIconPainter extends CustomPainter {
  /// Paints [icon] in [color].
  const MapButtonIconPainter(
    this.icon, {
    required this.color,
    required this.backgroundColor,
  });

  /// The icon to paint.
  final MapButtonIcon icon;

  /// The color of the icon.
  final Color color;

  /// The color behind the icon, for the parts cut out of it.
  final Color backgroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s / 12
      ..strokeCap = StrokeCap.round;
    final fill = Paint()..color = color;

    switch (icon) {
      case MapButtonIcon.zoomIn:
        canvas
          ..drawLine(c.translate(-s * .3, 0), c.translate(s * .3, 0), stroke)
          ..drawLine(c.translate(0, -s * .3), c.translate(0, s * .3), stroke);
      case MapButtonIcon.zoomOut:
        canvas.drawLine(
          c.translate(-s * .3, 0),
          c.translate(s * .3, 0),
          stroke,
        );
      case MapButtonIcon.locationOff || MapButtonIcon.location:
        canvas.drawCircle(c, s * .3, stroke);
        for (final (dx, dy) in const [(0, -1), (0, 1), (-1, 0), (1, 0)]) {
          canvas.drawLine(
            c.translate(dx * s * .3, dy * s * .3),
            c.translate(dx * s * .45, dy * s * .45),
            stroke,
          );
        }
        if (icon == MapButtonIcon.location) {
          canvas.drawCircle(c, s * .14, fill);
        }
      case MapButtonIcon.locationAndHeading:
        canvas.drawCircle(c, s * .42, stroke);
        final needle = Path()
          ..moveTo(c.dx, c.dy - s * .3)
          ..lineTo(c.dx + s * .12, c.dy)
          ..lineTo(c.dx, c.dy + s * .3)
          ..lineTo(c.dx - s * .12, c.dy)
          ..close();
        canvas
          ..save()
          ..translate(c.dx, c.dy)
          ..rotate(pi / 4)
          ..translate(-c.dx, -c.dy)
          ..drawPath(needle, fill)
          ..restore();
      case MapButtonIcon.info:
        canvas
          ..drawCircle(c, s * .45, fill)
          ..drawCircle(
            c.translate(0, -s * .2),
            s * .065,
            Paint()..color = backgroundColor,
          )
          ..drawLine(
            c.translate(0, -s * .04),
            c.translate(0, s * .24),
            Paint()
              ..color = backgroundColor
              ..strokeWidth = s * .12
              ..strokeCap = StrokeCap.round,
          );
      case MapButtonIcon.fullscreen || MapButtonIcon.fullscreenExit:
        // Each corner bends towards the edge, or towards the center to exit.
        final inward = icon == MapButtonIcon.fullscreenExit;
        for (final (dx, dy) in const [(-1, -1), (1, -1), (1, 1), (-1, 1)]) {
          final corner = c.translate(dx * s * .38, dy * s * .38);
          final along = inward ? -1 : 1;
          final tip = inward ? c.translate(dx * s * .14, dy * s * .14) : corner;
          canvas
            ..drawLine(tip, tip.translate(-dx * along * s * .22, 0), stroke)
            ..drawLine(tip, tip.translate(0, -dy * along * s * .22), stroke);
        }
      case MapButtonIcon.globe:
        canvas
          ..drawCircle(c, s * .42, stroke)
          ..drawOval(
            Rect.fromCenter(center: c, width: s * .4, height: s * .84),
            stroke,
          )
          ..drawLine(c.translate(-s * .42, 0), c.translate(s * .42, 0), stroke);
      case MapButtonIcon.terrain:
        final mountains = Path()
          ..moveTo(c.dx - s * .45, c.dy + s * .3)
          ..lineTo(c.dx - s * .12, c.dy - s * .3)
          ..lineTo(c.dx + s * .08, c.dy + s * .05)
          ..lineTo(c.dx + s * .2, c.dy - s * .12)
          ..lineTo(c.dx + s * .45, c.dy + s * .3)
          ..close();
        canvas.drawPath(mountains, fill);
    }
  }

  @override
  bool shouldRepaint(covariant MapButtonIconPainter oldDelegate) =>
      icon != oldDelegate.icon ||
      color != oldDelegate.color ||
      backgroundColor != oldDelegate.backgroundColor;
}
