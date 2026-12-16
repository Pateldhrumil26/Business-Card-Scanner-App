import 'package:flutter/material.dart';

/// Smooth 220ms fade + slight upward slide for top-level tab/screen transitions.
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
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return widget.child;
    }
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
