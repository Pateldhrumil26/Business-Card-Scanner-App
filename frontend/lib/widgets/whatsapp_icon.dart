import 'package:flutter/material.dart';

/// Matches the HTML prototype's crisp 24x24 WhatsApp speech-bubble + handset outline icon
/// as well as reusable screen entrance animation (220ms fade + 6px vertical slide).
class WhatsAppIcon extends StatelessWidget {
  final double size;
  final Color color;

  const WhatsAppIcon({
    super.key,
    this.size = 17,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _WhatsAppPainter(color),
    );
  }
}

class _WhatsAppPainter extends CustomPainter {
  final Color color;
  const _WhatsAppPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Speech bubble outline matching HTML prototype path
    final bubble = Path()
      ..moveTo(21 * scale, 11.5 * scale)
      ..arcToPoint(
        Offset(12.5 * scale, 20 * scale),
        radius: Radius.circular(8.5 * scale),
        clockwise: true,
      )
      ..arcToPoint(
        Offset(8.7 * scale, 19.1 * scale),
        radius: Radius.circular(8.5 * scale),
        clockwise: true,
      )
      ..lineTo(3 * scale, 21 * scale)
      ..lineTo(4.9 * scale, 15.3 * scale)
      ..arcToPoint(
        Offset(4 * scale, 11.5 * scale),
        radius: Radius.circular(8.5 * scale),
        clockwise: true,
      )
      ..arcToPoint(
        Offset(12.5 * scale, 3 * scale),
        radius: Radius.circular(8.5 * scale),
        clockwise: true,
      )
      ..arcToPoint(
        Offset(21 * scale, 11.5 * scale),
        radius: Radius.circular(8.5 * scale),
        clockwise: true,
      );

    canvas.drawPath(bubble, strokePaint);

    // Subtle inner handset curve
    final handset = Path()
      ..moveTo(9.5 * scale, 9.2 * scale)
      ..quadraticBezierTo(9.2 * scale, 12.2 * scale, 11.8 * scale, 14.0 * scale)
      ..quadraticBezierTo(13.8 * scale, 15.2 * scale, 15.3 * scale, 14.2 * scale);

    canvas.drawPath(handset, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _WhatsAppPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Smooth 220ms fade + slight upward slide matching `.animate-screen` in the HTML reference.
class ScreenEntryAnimation extends StatefulWidget {
  final Widget child;
  final Key? animationKey;

  const ScreenEntryAnimation({
    super.key,
    required this.child,
    this.animationKey,
  });

  @override
  State<ScreenEntryAnimation> createState() => _ScreenEntryAnimationState();
}

class _ScreenEntryAnimationState extends State<ScreenEntryAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..forward();

  @override
  void didUpdateWidget(covariant ScreenEntryAnimation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animationKey != widget.animationKey) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.018),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}
