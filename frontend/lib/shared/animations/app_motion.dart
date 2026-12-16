import 'package:flutter/material.dart';

/// Global ScanX Motion Design System tokens & reusable animation primitives.
class AppMotion {
  AppMotion._();

  static const Duration micro = Duration(milliseconds: 150);
  static const Duration button = Duration(milliseconds: 140);
  static const Duration card = Duration(milliseconds: 300);
  static const Duration page = Duration(milliseconds: 280);
  static const Duration sheet = Duration(milliseconds: 320);

  static const Curve standardCurve = Curves.easeOutCubic;
  static const Curve emphasizedCurve = Curves.easeOutBack;

  static bool isReducedMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// Staggered fade + subtle upward slide entrance for cards, list items, and sections.
class StaggeredEntrance extends StatelessWidget {
  final int index;
  final Widget child;
  final Duration duration;
  final double slideOffset;

  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
    this.duration = AppMotion.card,
    this.slideOffset = 14,
  });

  @override
  Widget build(BuildContext context) {
    if (AppMotion.isReducedMotion(context)) return child;
    final delayMs = (index.clamp(0, 7)) * 35;
    final totalMs = duration.inMilliseconds + delayMs;
    final delayFraction = totalMs == 0 ? 0.0 : delayMs / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(delayFraction, 1.0, curve: AppMotion.standardCurve),
      child: child,
      builder: (_, t, builtChild) {
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * slideOffset),
            child: builtChild,
          ),
        );
      },
    );
  }
}

/// Smoothly animates integer KPI counters from 0 (or previous value) to [value].
class AnimatedCounterText extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final String prefix;
  final String suffix;
  final Duration duration;

  const AnimatedCounterText({
    super.key,
    required this.value,
    this.style,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    if (AppMotion.isReducedMotion(context)) {
      return Text('$prefix$value$suffix', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: value.toDouble()),
      duration: duration,
      curve: AppMotion.standardCurve,
      builder: (_, val, _) => Text(
        '$prefix${val.round()}$suffix',
        style: style,
      ),
    );
  }
}

/// Consistent smooth fade + subtle slide page route for ScanX navigation.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, super.settings})
      : super(
          transitionDuration: AppMotion.page,
          reverseTransitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (context, _, _) => builder(context),
          transitionsBuilder: (context, animation, _, child) {
            if (AppMotion.isReducedMotion(context)) return child;
            final curved = CurvedAnimation(
              parent: animation,
              curve: AppMotion.standardCurve,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.03, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}
